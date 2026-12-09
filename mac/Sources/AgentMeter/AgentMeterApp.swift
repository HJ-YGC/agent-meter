import AppKit
import Combine
import SwiftUI

@main
enum AgentMeterApplication {
    @MainActor
    static func main() {
        let application = NSApplication.shared
        let delegate = AppDelegate()
        application.delegate = delegate
        application.setActivationPolicy(.accessory)
        application.run()
        withExtendedLifetime(delegate) {}
    }
}

@MainActor
private final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private let store = AgentMeterStore()
    private var statusItem: NSStatusItem!
    private var popover: NSPopover?
    private var storeObserver: AnyCancellable?
    private var globalMouseMonitor: Any?
    private var refreshTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(togglePopover)
            button.sendAction(on: .leftMouseUp)
            button.imagePosition = .imageOnly
        }

        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] _ in
            DispatchQueue.main.async {
                self?.closePopover()
            }
        }

        storeObserver = store.objectWillChange.sink { [weak self] _ in
            DispatchQueue.main.async {
                self?.updateStatusItem()
                self?.schedulePopoverAlignment()
            }
        }

        updateStatusItem()

        Task {
            await store.refreshVisible()
        }
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            Task { @MainActor in
                await self?.store.refreshVisible()
            }
        }

        if ProcessInfo.processInfo.arguments.contains("--show-popover") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
                self?.showPopover()
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        refreshTimer?.invalidate()
        if let globalMouseMonitor {
            NSEvent.removeMonitor(globalMouseMonitor)
        }
        if let statusItem {
            NSStatusBar.system.removeStatusItem(statusItem)
        }
    }

    private func updateStatusItem() {
        guard let button = statusItem?.button else { return }
        StatusBarRenderer.applyCombined(
            providers: store.orderedVisibleProviders,
            states: store.states,
            to: button
        )
    }

    @objc private func togglePopover() {
        if popover?.isShown == true {
            closePopover()
        } else {
            showPopover()
        }
    }

    private func showPopover() {
        guard let button = statusItem?.button else { return }

        let newPopover = NSPopover()
        newPopover.behavior = .transient
        newPopover.animates = true
        newPopover.delegate = self
        let hostingController = NSHostingController(rootView: MenuContentView(store: store))
        hostingController.sizingOptions = .preferredContentSize
        newPopover.contentViewController = hostingController
        popover = newPopover
        newPopover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        schedulePopoverAlignment()
    }

    private func schedulePopoverAlignment() {
        DispatchQueue.main.async { [weak self] in
            self?.alignPopoverToMenuBar()
            DispatchQueue.main.async { [weak self] in
                self?.alignPopoverToMenuBar()
            }
        }
    }

    private func alignPopoverToMenuBar() {
        guard
            let popover,
            popover.isShown,
            let button = statusItem?.button,
            let popoverWindow = popover.contentViewController?.view.window,
            let screen = button.window?.screen ?? popoverWindow.screen ?? NSScreen.main
        else { return }

        var origin = popoverWindow.frame.origin
        origin.y = screen.visibleFrame.maxY - popoverWindow.frame.height
        popoverWindow.setFrameOrigin(origin)
    }

    private func closePopover() {
        guard let popover, popover.isShown else { return }
        popover.performClose(nil)
    }

    func popoverDidClose(_ notification: Notification) {
        guard (notification.object as? NSPopover) === popover else { return }
        popover?.contentViewController = nil
        popover = nil
    }
}
