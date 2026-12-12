import Foundation

/// `--demo` shows made-up data, for screenshots and trying the app without touching anything real.
enum Demo {
    static let on = CommandLine.arguments.contains("--demo")
    /// For promo captures: MM_DEMO_STATE=after shows the Mac once Chrome was quit; MM_HOVER=<row id> and
    /// MM_EXPAND=1 force a row's hover / the Claude Code list open, since screenshots can't hover.
    static let env = ProcessInfo.processInfo.environment
    static var after: Bool { on && env["MM_DEMO_STATE"] == "after" }

    static var snapshot: MemorySnapshot {
        var s = MemorySnapshot()
        let gb: UInt64 = 1_073_741_824
        s.total = 8 * gb; s.app = 3 * gb; s.wired = 2 * gb; s.compressed = 2 * gb
        s.swapUsed = 3 * gb + gb / 2; s.swapTotal = 4 * gb; s.pressureLevel = 2; s.freePercent = 28
        s.swapInRate = 9 * 1_048_576; s.cpuUsage = 34; s.diskFree = 60 * gb
        if after {
            s.app = 2 * gb; s.compressed = gb; s.swapUsed = gb; s.pressureLevel = 1; s.freePercent = 54; s.swapInRate = 0
        }
        return s
    }

    /// 3 minutes of made-up pressure readings for the header graph: climbing into the red, or (after) dropping back.
    static var pressureSeries: [Double] {
        (0..<Config.historyLength).map { i in
            let t = Double(i) / Double(Config.historyLength - 1)
            let base = after ? (t < 0.8 ? 70 + 6 * sin(t * 9) : 72 - (t - 0.8) / 0.2 * 26) : 48 + 22 * t + 5 * sin(t * 11)
            return base + 2 * sin(Double(i) * 1.7)
        }
    }
    static func jitter(_ p: Int, _ tick: Int) -> Double { Double(p) + 1.5 * sin(Double(tick) * 1.3) }

    static func scan() -> ScanResult {
        let mb: UInt64 = 1_048_576
        func app(_ name: String, _ path: String, _ id: String, _ m: UInt64, _ n: Int) -> ProcGroup {
            ProcGroup(id: path, kind: .app, name: name, memory: m * mb, pids: Array(repeating: 1, count: n), bundlePath: path, bundleID: id)
        }
        func session(_ pid: pid_t, _ title: String, _ folder: String, _ m: UInt64, _ minsAgo: Double) -> ProcGroup {
            var g = ProcGroup(id: "s\(pid)", kind: .claudeSession, name: folder, memory: m * mb, pids: [pid, pid + 1], rootPid: pid,
                              started: Date().addingTimeInterval(-7200), cwd: "/Users/demo/\(folder)")
            g.fromDesktop = true; g.sessionTitle = title; g.lastActivity = Date().addingTimeInterval(-minsAgo * 60)
            g.mcpCount = 4; g.mcpMemory = 110 * mb
            return g
        }
        var r = ScanResult()
        r.groups = [
            app("Google Chrome", "/Applications/Google Chrome.app", "com.google.Chrome", 2150, 19),
            app("Claude", "/Applications/Claude.app", "com.anthropic.claudefordesktop", 1700, 16),
            app("Spotify", "/Applications/Spotify.app", "com.spotify.client", 820, 7),
            app("Slack", "/Applications/Slack.app", "com.tinyspeck.slackmacgap", 560, 6),
            app("Messages", "/System/Applications/Messages.app", "com.apple.MobileSMS", 180, 2),
            session(90001, "Fix checkout flow", "shop-app", 420, 1),
            session(90011, "Write launch blog post", "website", 310, 48),
            session(90021, "Refactor auth", "api", 290, 160),
            { var g = session(90031, "billing-service", "billing-service", 340, 6); g.agent = .codex; g.sessionTitle = nil
              g.fromDesktop = false; g.mcpCount = 2; g.mcpMemory = 60 * mb; return g }(),
            ProcGroup(id: "system", kind: .system, name: "macOS & system services", memory: 2300 * mb),
        ]
        if after { r.groups.removeAll { $0.bundleID == "com.google.Chrome" } }
        return r
    }

    static var diskItems: [DiskItem] {
        let gb: UInt64 = 1_073_741_824
        return [("~/Downloads/Vacation footage", 18 * gb), ("~/Movies/Old project exports", 9 * gb),
                ("~/Library/Developer/Xcode/DerivedData/MyApp", 4 * gb), ("~/Downloads/installer.dmg", gb)]
            .map { DiskItem(url: URL(fileURLWithPath: NSString(string: $0.0).expandingTildeInPath), size: $0.1) }
    }
}
