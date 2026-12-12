import Foundation

/// Running total of memory handed back by quitting apps and pausing Claude sessions, over the last 7 days.
/// Stored in UserDefaults as a short list of (time, bytes, kind) entries; nothing leaves the Mac.
struct FreedStats: Equatable {
    var bytes: UInt64 = 0
    var sessions = 0
    var apps = 0

    /// "Freed 14.2 GB this week · 37 sessions paused", or nil before anything was freed.
    var summary: String? {
        guard bytes > 0 else { return nil }
        var parts = ["Freed \(fmtBytes(bytes)) this week"]
        if sessions > 0 { parts.append("\(sessions) session\(sessions == 1 ? "" : "s") paused") }
        else if apps > 0 { parts.append("\(apps) app\(apps == 1 ? "" : "s") quit") }
        return parts.joined(separator: " · ")
    }
}

enum FreedLog {
    enum Kind: String { case session, app }
    private static let key = "freedLog"
    private static let window: TimeInterval = 7 * 24 * 3600

    static func record(_ bytes: UInt64, _ kind: Kind) {
        guard bytes > 0, !Demo.on else { return }
        var list = entries()
        list.append(["t": Date().timeIntervalSince1970, "b": Double(bytes), "k": kind.rawValue])
        UserDefaults.standard.set(list, forKey: key)
    }

    static func stats() -> FreedStats {
        if Demo.on { return FreedStats(bytes: 15_247_000_000, sessions: 37, apps: 9) }
        var s = FreedStats()
        for e in entries() {
            s.bytes += UInt64(e["b"] as? Double ?? 0)
            if e["k"] as? String == Kind.session.rawValue { s.sessions += 1 } else { s.apps += 1 }
        }
        return s
    }

    /// Entries from the last 7 days; older ones are dropped on the next write.
    private static func entries() -> [[String: Any]] {
        let cutoff = Date().timeIntervalSince1970 - window
        return (UserDefaults.standard.array(forKey: key) as? [[String: Any]] ?? []).filter { ($0["t"] as? Double ?? 0) > cutoff }
    }
}
