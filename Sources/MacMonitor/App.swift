import AppKit
import Combine
import SwiftUI
import UserNotifications

@main
struct MacMonitorMain {
    static func main() {
        if CommandLine.arguments.contains("--dump") { dump(); return }
        if CommandLine.arguments.contains("--diagnostics") {
            MainActor.assumeIsolated {
                let m = Monitor(); m.start()
                RunLoop.main.run(until: Date().addingTimeInterval(4))
                print(m.diagnostics())
            }
            return
        }
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)   // menu bar only, no Dock icon
        app.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate, UNUserNotificationCenterDelegate {
    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    private let monitor = Monitor()
    private var sub: AnyCancellable?
    private var styleSub: AnyCancellable?
    private var hotkey: Hotkey?
    private var outsideClick: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        if Demo.on, let look = Demo.env["MM_APPEARANCE"] { NSApp.appearance = NSAppearance(named: look == "light" ? .aqua : .darkAqua) }
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.target = self
        statusItem.button?.action = #selector(toggle)
        statusItem.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])

        let host = NSHostingController(rootView: PopoverView().environmentObject(monitor))
        host.sizingOptions = .preferredContentSize
        popover.contentViewController = host
        popover.appearance = NSApp.appearance
        popover.behavior = .transient
        popover.delegate = self

        sub = monitor.$mem.sink { [weak self] in self?.render($0) }
        styleSub = monitor.$menuBarStyle.dropFirst().sink { [weak self] _ in
            DispatchQueue.main.async { if let s = self?.monitor.mem { self?.render(s) } }
        }
        hotkey = Hotkey { [weak self] in self?.toggle() }
        if Bundle.main.bundleIdentifier != nil {
            UNUserNotificationCenter.current().delegate = self
            Monitor.registerNotificationActions()
        }
        monitor.start()
        if !monitor.onboarded {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
                if self?.popover.isShown == false { self?.toggle() }
            }
        }
        if CommandLine.arguments.contains("--open") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in self?.toggle() }
        }
    }

    private func render(_ s: MemorySnapshot) {
        let dot: NSColor = switch s.health {
        case .healthy: .systemGreen
        case .strained: .systemOrange
        case .critical: .systemRed
        }
        let title = NSMutableAttributedString(string: "● ", attributes: [
            .foregroundColor: dot, .font: NSFont.systemFont(ofSize: 10),
            .baselineOffset: 1,
        ])
        let text: String
        statusItem.button?.image = monitor.menuBarStyle == "graph" ? miniGraph(color: dot) : nil
        statusItem.button?.imagePosition = .imageLeft
        switch monitor.menuBarStyle {
        case "free": text = "\(fmtBytes(s.total > s.used ? s.total - s.used : 0)) free"
        case "lag": text = s.swapInRate < 1_048_576 ? "no lag" : fmtRate(s.swapInRate)
        case "dot": text = ""
        default: text = "\(s.pressurePercent)%"
        }
        title.append(NSAttributedString(string: text, attributes: [
            .foregroundColor: NSColor.labelColor,
            .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium),
        ]))
        if text.isEmpty { title.deleteCharacters(in: NSRange(location: 1, length: 1)) }
        if monitor.menuBarStyle == "graph" { title.deleteCharacters(in: NSRange(location: 0, length: 2)) }   // the graph replaces the dot
        statusItem.button?.attributedTitle = title
        // Fixed width per style (sized for the widest possible value), so the item — and the panel hanging from it —
        // doesn't jiggle as numbers change.
        let widest: String = switch monitor.menuBarStyle {
        case "free": "● 88.8 GB free"
        case "lag": "● 888 MB/s"
        case "dot": "●"
        default: "● 100%"
        }
        let w = NSAttributedString(string: widest, attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)]).size().width
        statusItem.length = ceil(w) + 12 + (monitor.menuBarStyle == "graph" ? 22 : 0)
        statusItem.button?.toolTip = "Memory \(fmtBytes(s.used)) / \(fmtBytes(s.total)) · Swap \(fmtBytes(s.swapUsed))"
    }

    /// The last minute of memory pressure as a tiny line, for the "Graph + %" menu bar style.
    private func miniGraph(color: NSColor) -> NSImage {
        let vals = Array(monitor.recent.suffix(30))
        let size = NSSize(width: 26, height: 14)
        return NSImage(size: size, flipped: false) { rect in
            guard vals.count > 1 else { return true }
            let lo = max(0, (vals.min() ?? 0) - 8), hi = min(100, max(lo + 25, (vals.max() ?? 100) + 4))
            let path = NSBezierPath()
            for (i, v) in vals.enumerated() {
                let p = NSPoint(x: rect.width * CGFloat(i) / CGFloat(vals.count - 1),
                                y: 2 + (rect.height - 4) * CGFloat((v - lo) / (hi - lo)))
                if i == 0 { path.move(to: p) } else { path.line(to: p) }
            }
            path.lineWidth = 1.6; path.lineJoinStyle = .round; path.lineCapStyle = .round
            color.setStroke(); path.stroke()
            return true
        }
    }

    /// Right-click: quick actions without opening the panel.
    private func showQuickMenu() {
        let menu = NSMenu()
        menu.autoenablesItems = false
        let idle = monitor.rows.filter { $0.kind == .claudeAll }.flatMap(\.children).filter { $0.runningTask == nil }
        menu.addItem(ActionItem("Pause idle AI sessions", enabled: !idle.isEmpty) { [weak self] in self?.monitor.pauseUnusedNow() })
        let mine = monitor.rows.filter { $0.kind == .app && self.monitor.expendable.contains($0.bundleID ?? "-") }
        menu.addItem(ActionItem(mine.isEmpty ? "Quit ⚡ apps" : "Quit ⚡ apps (\(mine.map(\.name).joined(separator: ", ")))",
                                enabled: !mine.isEmpty) { [weak self] in self?.monitor.handleNotificationAction("free") })
        menu.addItem(.separator())
        menu.addItem(ActionItem("Open panel   ⌥⌘M") { [weak self] in self?.toggle() })
        menu.addItem(ActionItem("History") { [weak self] in self?.open(.history) })
        menu.addItem(ActionItem("Settings…") { [weak self] in self?.open(.settings) })
        menu.addItem(.separator())
        menu.addItem(ActionItem("Quit Mac Memory Monitor") { NSApp.terminate(nil) })
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    private func open(_ screen: Screen) {
        monitor.requestedScreen = screen
        if !popover.isShown { toggle() }
    }

    @objc private func toggle() {
        if NSApp.currentEvent?.type == .rightMouseUp { showQuickMenu(); return }
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            monitor.visible = true
            // A fresh panel every time, so it always opens on the main page (not where you left it).
            let host = NSHostingController(rootView: PopoverView().environmentObject(monitor))
            host.sizingOptions = .preferredContentSize
            popover.contentViewController = host
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
            popover.contentViewController?.view.window?.makeKey()
            // Any click in another app or on the desktop closes the panel, whatever screen it's on.
            outsideClick = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] _ in
                Task { @MainActor in self?.popover.performClose(nil) }
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) { monitor.history.save() }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler done: @escaping () -> Void) {
        let id = response.actionIdentifier
        Task { @MainActor in
            if id == "open" || id == UNNotificationDefaultActionIdentifier {
                if !self.popover.isShown { self.toggle() }
            } else {
                self.monitor.handleNotificationAction(id)
            }
            done()
        }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
        done([.banner, .sound])
    }

    func popoverDidClose(_ notification: Notification) {
        monitor.visible = false
        if let m = outsideClick { NSEvent.removeMonitor(m); outsideClick = nil }
    }
}

/// `MacMonitor --dump` prints one reading to the terminal (for checking the numbers).
private func dump() {
    let sampler = SystemSampler(), scanner = ProcessScanner()
    _ = sampler.sample(); _ = scanner.scan()
    Thread.sleep(forTimeInterval: 2)
    let s = sampler.sample(), r = scanner.scan()
    print("pressure \(s.pressurePercent)% level \(s.pressureLevel) health \(s.health)")
    print("apps \(fmtBytes(s.app)) wired \(fmtBytes(s.wired)) compressed \(fmtBytes(s.compressed)) (holding \(fmtBytes(s.compressedOriginal))) of \(fmtBytes(s.total))")
    print("swap \(fmtBytes(s.swapUsed))/\(fmtBytes(s.swapTotal)) in \(fmtRate(s.swapInRate)) out \(fmtRate(s.swapOutRate)) cpu \(Int(s.cpuUsage))% disk free \(fmtBytes(s.diskFree))")
    for g in r.groups.sorted(by: { $0.memory > $1.memory }).prefix(25) {
        var flags = ""
        if g.kind == .claudeSession { flags = (g.sessionTitle.map { " “\($0)”" } ?? "") + (g.lastActivity.map { " [last \(fmtDuration(Date().timeIntervalSince($0))) ago]" } ?? "") + (g.fromDesktop ? " [desktop]" : " [terminal]") + (g.runningTask.map { " [task: \($0)]" } ?? "") }
        print(String(format: "%9@ %5.0f%%  %3d  %@  %@%@", fmtBytes(g.memory), g.cpu, g.processCount, "\(g.kind)", g.name, flags))
    }
    for h in r.hogs { print("HOG \(h.name) \(Int(h.cpu))%") }
    print("spotlight cpu \(Int(r.spotlightCPU))%")
}


/// A menu item that runs a closure.
final class ActionItem: NSMenuItem {
    private let run: () -> Void
    init(_ title: String, enabled: Bool = true, _ run: @escaping () -> Void) {
        self.run = run
        super.init(title: title, action: #selector(fire), keyEquivalent: "")
        target = self
        isEnabled = enabled
    }
    required init(coder: NSCoder) { fatalError() }
    @objc private func fire() { run() }
}
