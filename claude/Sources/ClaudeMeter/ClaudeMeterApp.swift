import AppKit
import Combine
import SwiftUI

@main
enum ClaudeMeterApplication {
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
    private let store = UsageStore()
    private var popover: NSPopover?
    private var statusItem: NSStatusItem!
    private var storeObserver: AnyCancellable?
    private var globalMouseMonitor: Any?
    private var refreshTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        guard let button = statusItem.button else { return }
        button.target = self
        button.action = #selector(togglePopover)
        button.sendAction(on: .leftMouseUp)
        button.imagePosition = .imageLeading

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
            await store.refresh()
        }
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            Task { @MainActor in
                await self?.store.refresh()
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

    @objc private func togglePopover() {
        if popover?.isShown == true {
            closePopover()
        } else {
            showPopover()
        }
    }

    private func showPopover() {
        guard let button = statusItem.button else { return }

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
            let button = statusItem.button,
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
        popover?.contentViewController = nil
        popover = nil
    }

    private func updateStatusItem() {
        guard let button = statusItem.button else { return }

        let image: NSImage?
        if store.isLoading && store.snapshot == nil {
            image = NSImage(systemSymbolName: "arrow.triangle.2.circlepath", accessibilityDescription: "Claude 사용량 불러오는 중")
        } else if store.errorMessage != nil && store.snapshot == nil {
            image = NSImage(systemSymbolName: "exclamationmark.circle", accessibilityDescription: "Claude 사용량 오류")
        } else {
            image = Self.makeClaudeStatusIcon()
        }
        image?.isTemplate = true
        button.image = image

        if let remainingPercent = store.snapshot?.headlineRemainingPercent {
            button.title = " \(remainingPercent)%"
        } else {
            button.title = ""
        }
    }

    private static func makeClaudeStatusIcon() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { _ in
            NSColor.labelColor.setStroke()
            NSColor.labelColor.setFill()

            let cx: CGFloat = 9.0
            let cy: CGFloat = 9.0

            // Claude starburst (12 alternating rays radiating from a solid core)
            let rayCount = 12
            let angleOffset: CGFloat = .pi / 24
            for i in 0..<rayCount {
                let angle = angleOffset + (CGFloat(i) * (2 * .pi / CGFloat(rayCount)))
                let length: CGFloat = (i % 2 == 0) ? 7.3 : 5.9
                let ray = NSBezierPath()
                ray.lineWidth = (i % 2 == 0) ? 1.55 : 1.35
                ray.lineCapStyle = .round
                ray.move(to: NSPoint(x: cx, y: cy))
                ray.line(to: NSPoint(
                    x: cx + cos(angle) * length,
                    y: cy + sin(angle) * length
                ))
                ray.stroke()
            }

            let coreRadius: CGFloat = 2.35
            let core = NSBezierPath(ovalIn: NSRect(
                x: cx - coreRadius,
                y: cy - coreRadius,
                width: coreRadius * 2,
                height: coreRadius * 2
            ))
            core.fill()

            return true
        }
        image.isTemplate = true
        return image
    }
}
