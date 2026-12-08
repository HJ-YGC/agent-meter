import AppKit
import Combine
import SwiftUI

@main
enum AgyMeterApplication {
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

        if let snapshot = store.snapshot,
           let fiveHour = snapshot.fiveHourRemainingPercent,
           let weekly = snapshot.weeklyRemainingPercent {
            let image = Self.makeStackedStatusImage(fiveHour: fiveHour, weekly: weekly)
            image.accessibilityDescription = "Gemini 5시간 \(fiveHour)%, 7일 \(weekly)%"
            button.imagePosition = .imageOnly
            button.image = image
            button.title = ""
            return
        }

        let image: NSImage?
        if store.isLoading && store.snapshot == nil {
            image = NSImage(systemSymbolName: "arrow.triangle.2.circlepath", accessibilityDescription: "Agy 사용량 불러오는 중")
        } else if store.errorMessage != nil && store.snapshot == nil {
            image = NSImage(systemSymbolName: "exclamationmark.circle", accessibilityDescription: "Agy 사용량 오류")
        } else {
            image = Self.makeAgyStatusIcon()
        }
        image?.isTemplate = true
        button.imagePosition = .imageLeading
        button.image = image

        if let snapshot = store.snapshot {
            if let fiveHour = snapshot.fiveHourRemainingPercent {
                button.title = " 5h \(fiveHour)%"
            } else {
                button.title = " \(snapshot.headlineRemainingPercent)%"
            }
        } else {
            button.title = ""
        }
    }

    private static func makeStackedStatusImage(fiveHour: Int, weekly: Int) -> NSImage {
        let height: CGFloat = 22.0
        let starOuter: CGFloat = 9.5
        let starInner: CGFloat = 2.25
        let starCenterX: CGFloat = 10.0
        let textStartX: CGFloat = starCenterX + starOuter + 4.0

        let labelFont = NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .semibold)
        let valueFont = NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .bold)

        let labelAttrs: [NSAttributedString.Key: Any] = [
            .font: labelFont,
            .foregroundColor: NSColor.labelColor.withAlphaComponent(0.85),
        ]
        let valueAttrs: [NSAttributedString.Key: Any] = [
            .font: valueFont,
            .foregroundColor: NSColor.labelColor,
        ]

        let topLabel = NSAttributedString(string: "5h", attributes: labelAttrs)
        let bottomLabel = NSAttributedString(string: "7d", attributes: labelAttrs)
        let topValue = NSAttributedString(string: "\(fiveHour)%", attributes: valueAttrs)
        let bottomValue = NSAttributedString(string: "\(weekly)%", attributes: valueAttrs)

        let labelWidth = ceil(max(topLabel.size().width, bottomLabel.size().width))
        let valueWidth = ceil(max(topValue.size().width, bottomValue.size().width))
        let columnGap: CGFloat = 3.0
        let totalWidth = ceil(textStartX + labelWidth + columnGap + valueWidth + 1.0)

        let capHeight = valueFont.capHeight
        let lineGap: CGFloat = 1.8
        let totalTextHeight = capHeight * 2.0 + lineGap
        let topCapY = (height - totalTextHeight) / 2.0
        let bottomCapY = topCapY + capHeight + lineGap
        let topOffset = valueFont.ascender - capHeight
        let topDrawY = topCapY - topOffset
        let bottomDrawY = bottomCapY - topOffset

        let valueRightX = textStartX + labelWidth + columnGap + valueWidth

        let image = NSImage(size: NSSize(width: totalWidth, height: height), flipped: true) { _ in
            NSColor.labelColor.setFill()
            drawGeminiStar(cx: starCenterX, cy: height / 2.0, outer: starOuter, inner: starInner)

            topLabel.draw(at: NSPoint(x: textStartX, y: topDrawY))
            topValue.draw(at: NSPoint(x: valueRightX - topValue.size().width, y: topDrawY))

            bottomLabel.draw(at: NSPoint(x: textStartX, y: bottomDrawY))
            bottomValue.draw(at: NSPoint(x: valueRightX - bottomValue.size().width, y: bottomDrawY))

            return true
        }
        image.isTemplate = true
        return image
    }

    private static func makeAgyStatusIcon() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { _ in
            NSColor.labelColor.setFill()
            drawGeminiStar(cx: 9.0, cy: 9.0, outer: 7.4, inner: 1.75)
            return true
        }
        image.isTemplate = true
        return image
    }

    private static func drawGeminiStar(cx: CGFloat, cy: CGFloat, outer: CGFloat, inner: CGFloat) {
        let star = NSBezierPath()
        star.move(to: NSPoint(x: cx, y: cy + outer))
        star.curve(
            to: NSPoint(x: cx + outer, y: cy),
            controlPoint1: NSPoint(x: cx + inner * 0.4, y: cy + inner * 1.4),
            controlPoint2: NSPoint(x: cx + inner * 1.4, y: cy + inner * 0.4)
        )
        star.curve(
            to: NSPoint(x: cx, y: cy - outer),
            controlPoint1: NSPoint(x: cx + inner * 1.4, y: cy - inner * 0.4),
            controlPoint2: NSPoint(x: cx + inner * 0.4, y: cy - inner * 1.4)
        )
        star.curve(
            to: NSPoint(x: cx - outer, y: cy),
            controlPoint1: NSPoint(x: cx - inner * 0.4, y: cy - inner * 1.4),
            controlPoint2: NSPoint(x: cx - inner * 1.4, y: cy - inner * 0.4)
        )
        star.curve(
            to: NSPoint(x: cx, y: cy + outer),
            controlPoint1: NSPoint(x: cx - inner * 1.4, y: cy + inner * 0.4),
            controlPoint2: NSPoint(x: cx - inner * 0.4, y: cy + inner * 1.4)
        )
        star.close()
        star.fill()
    }
}
