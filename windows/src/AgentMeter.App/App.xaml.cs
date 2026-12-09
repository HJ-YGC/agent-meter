using System.Windows;
using AgentMeter.App.Infrastructure;
using AgentMeter.Core;

namespace AgentMeter.App;

public partial class App : Application
{
    private const string InstanceMutexName = @"Local\AgentMeter.SingleInstance";
    private const string ActivateEventName = @"Local\AgentMeter.Activate";
    private const string QuitEventName = @"Local\AgentMeter.Quit";

    private Mutex? _instanceMutex;
    private bool _ownsMutex;
    private readonly List<(EventWaitHandle Event, RegisteredWaitHandle Registration)> _signals = [];
    private AppController? _controller;

    protected override void OnStartup(StartupEventArgs e)
    {
        base.OnStartup(e);

        var arguments = StartupArguments.Parse(e.Args);
        if (arguments.ExportIconsDirectory is { } exportDirectory)
        {
            TrayIconExporter.Export(exportDirectory);
            Shutdown();
            return;
        }

        if (arguments.Quit)
        {
            SignalRunningInstance(QuitEventName);
            Shutdown();
            return;
        }

        _instanceMutex = new Mutex(initiallyOwned: true, InstanceMutexName, out _ownsMutex);
        if (!_ownsMutex)
        {
            // 이미 실행 중이면 그 인스턴스에 창을 열라고 알리고 끝냅니다.
            SignalRunningInstance(ActivateEventName);
            Shutdown();
            return;
        }

        DispatcherUnhandledException += (_, args) =>
        {
            Log.Error("처리되지 않은 UI 예외", args.Exception);
            args.Handled = true;
        };
        AppDomain.CurrentDomain.UnhandledException += (_, args) =>
            Log.Error("처리되지 않은 예외", args.ExceptionObject as Exception);
        TaskScheduler.UnobservedTaskException += (_, args) =>
        {
            Log.Error("관찰되지 않은 작업 예외", args.Exception);
            args.SetObserved();
        };

        ThemeManager.Initialize();

        IReadOnlyList<IUsageProvider> providers = arguments.Demo
            ? DemoProvider.CreateAll()
            : [new CodexProvider(), new ClaudeProvider(), new AgyProvider()];
        _controller = new AppController(AppSettings.Load(), providers);
        _controller.Start(arguments.ShowPopup);

        ListenForSignal(ActivateEventName, () => _controller?.ShowPopupAtDefaultPosition());
        ListenForSignal(QuitEventName, Shutdown);

        Log.Info(arguments.Demo ? "Agent Meter 시작 (데모 모드)" : "Agent Meter 시작");
    }

    protected override void OnExit(ExitEventArgs e)
    {
        foreach (var (signal, registration) in _signals)
        {
            registration.Unregister(null);
            signal.Dispose();
        }
        _controller?.Dispose();
        ThemeManager.Shutdown();
        if (_ownsMutex)
        {
            _instanceMutex?.ReleaseMutex();
        }
        _instanceMutex?.Dispose();
        base.OnExit(e);
    }

    /// <summary>다른 프로세스(두 번째 실행, --quit)가 보내는 신호를 받아 UI 스레드에서 처리합니다.</summary>
    private void ListenForSignal(string name, Action action)
    {
        var signal = new EventWaitHandle(false, EventResetMode.AutoReset, name);
        var registration = ThreadPool.RegisterWaitForSingleObject(
            signal,
            (_, _) => Dispatcher.BeginInvoke(action),
            null,
            Timeout.Infinite,
            executeOnlyOnce: false);
        _signals.Add((signal, registration));
    }

    private static void SignalRunningInstance(string name)
    {
        try
        {
            using var existing = EventWaitHandle.OpenExisting(name);
            existing.Set();
        }
        catch (WaitHandleCannotBeOpenedException)
        {
        }
    }
}
