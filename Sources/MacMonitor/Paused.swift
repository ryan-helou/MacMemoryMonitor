import AppKit

/// A session that was paused to free memory, kept for 3 days so it can be resumed with one click.
struct PausedSession: Codable, Identifiable, Hashable {
    var id = UUID().uuidString
    let agent: Agent
    let title: String
    let cwd: String?
    let sessionID: String?
    let fromDesktop: Bool
    let at: Date
    let memory: UInt64
}

enum PausedStore {
    private static let key = "pausedSessions"
    private static let keepFor: TimeInterval = 3 * 86_400

    static func load() -> [PausedSession] {
        if Demo.on {
            return [PausedSession(agent: .claude, title: "Update onboarding copy", cwd: "/Users/demo/website", sessionID: nil,
                                  fromDesktop: true, at: Date().addingTimeInterval(-3 * 3600), memory: 280 * 1_048_576)]
        }
        guard let d = UserDefaults.standard.data(forKey: key),
              let list = try? JSONDecoder().decode([PausedSession].self, from: d) else { return [] }
        return list.filter { Date().timeIntervalSince($0.at) < keepFor }
    }

    static func save(_ list: [PausedSession]) {
        guard !Demo.on else { return }
        let kept = Array(list.filter { Date().timeIntervalSince($0.at) < keepFor }.sorted { $0.at > $1.at }.prefix(12))
        UserDefaults.standard.set(try? JSONEncoder().encode(kept), forKey: key)
    }

    /// Desktop Claude sessions live in the Claude app's sidebar; everything else reopens in a new terminal window,
    /// in the session's folder, with the agent's own resume command.
    static func resume(_ p: PausedSession) {
        if p.agent == .claude && p.fromDesktop {
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.anthropic.claudefordesktop") {
                NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
            }
            return
        }
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("MacMemoryMonitor")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let script = dir.appendingPathComponent("resume-\(p.agent.rawValue).command")
        let cd = p.cwd.map { "cd \(shellQuote($0)) && " } ?? ""
        let body = "#!/bin/zsh -l\nclear\n\(cd)exec \(p.agent.resumeCommand(p.sessionID.map(shellQuote)))\n"
        try? body.write(to: script, atomically: true, encoding: .utf8)
        try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
        NSWorkspace.shared.open(script)
    }

    private static func shellQuote(_ s: String) -> String { "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'" }
}

/// A short message at the bottom of the panel after an action, with an optional undo-style button.
struct Toast: Identifiable {
    let id = UUID()
    let text: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil
}

/// One-tap setups for the automatic features.
enum Preset: String, CaseIterable, Identifiable {
    case gentle, balanced, aggressive
    var id: String { rawValue }
    var name: String { rawValue.capitalized }
    var icon: String { ["gentle": "leaf", "balanced": "scalemass", "aggressive": "bolt"][rawValue]! }
    var blurb: String {
        switch self {
        case .gentle: "Pauses after an hour"
        case .balanced: "Pauses after 15 min"
        case .aggressive: "Frees memory early"
        }
    }
}
