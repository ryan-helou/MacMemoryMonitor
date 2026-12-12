import AppKit
import SwiftUI

extension MemorySnapshot.Health {
    var color: Color {
        switch self { case .healthy: .green; case .strained: .orange; case .critical: .red }
    }
    var title: String {
        switch self { case .healthy: "Running smoothly"; case .strained: "Under strain"; case .critical: "Out of memory — lagging" }
    }
}

struct PopoverView: View {
    @EnvironmentObject var m: Monitor
    @State private var screen: Screen = {
        switch CommandLine.arguments.first(where: { $0.hasPrefix("--screen=") })?.dropFirst(9) {
        case "history": .history
        case "disk": .disk
        case "settings": .settings
        case "tips": .tips
        default: .main
        }
    }()
    @State private var showAll = false

    private let shortList = 6

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !m.onboarded && !Demo.on && !CommandLine.arguments.contains(where: { $0.hasPrefix("--screen=") }) {
                OnboardingView()
            } else if screen == .settings {
                SettingsView(close: { screen = .main })
            } else if screen == .history {
                HistoryView(close: { screen = .main })
            } else if screen == .tips {
                VStack(alignment: .leading, spacing: 10) {
                    ScreenHeader(title: "Tips", close: { screen = .main })
                    ScrollView {
                        VStack(spacing: 8) { ForEach(m.tips) { TipCard(tip: $0) } }
                    }
                    .frame(maxHeight: 430)
                }
            } else if screen == .disk {
                DiskView(close: { screen = .main })
            } else {
                HeaderView(go: { screen = $0 })
                if let first = m.tips.first {
                    TipCard(tip: first, compact: true, more: m.tips.count - 1, showMore: { screen = .tips })
                    if m.tips.count > 1 && first.action != nil {
                        Button { screen = .tips } label: {
                            Label("\(m.tips.count - 1) more tip\(m.tips.count == 2 ? "" : "s")", systemImage: "chevron.right")
                                .labelStyle(TrailingIcon())
                        }
                        .buttonStyle(.link).font(.caption)
                    }
                } else if m.mem.health == .healthy {
                    HealthyCard()
                }
                list
            }
        }
        .padding(16)
        .frame(width: 380)
        .overlay(alignment: .bottom) {
            if let t = m.toast {
                ToastView(toast: t).padding(12)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.3), value: m.toast?.id)
        .background(Demo.on ? Color(nsColor: .windowBackgroundColor) : .clear)
        .onAppear { if let s = m.requestedScreen { screen = s; m.requestedScreen = nil } }
        .onChange(of: m.requestedScreen) { if let s = m.requestedScreen { screen = s; m.requestedScreen = nil } }
    }

    @ViewBuilder private var list: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Using the most memory").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)
            let rows = showAll ? m.rows : Array(m.rows.filter { $0.kind != .system }.prefix(shortList))
            if showAll {
                ScrollView { LazyVStack(spacing: 1) { ForEach(rows) { GroupRow(group: $0) } } }.frame(height: 300)
            } else {
                VStack(spacing: 1) { ForEach(rows) { GroupRow(group: $0) } }
            }
            if m.rows.count > shortList {
                Button(showAll ? "Show less" : "Show all \(m.rows.count)") {
                    withAnimation(.easeOut(duration: 0.15)) { showAll.toggle() }
                }
                .buttonStyle(.link).font(.caption)
            }
        }
    }
}

/// Shown instead of a tip when nothing needs doing.
struct HealthyCard: View {
    @EnvironmentObject var m: Monitor
    var body: some View {
        let sessions = m.rows.filter { $0.kind == .claudeAll }.flatMap(\.children)
        let free = m.mem.total > m.mem.used ? m.mem.total - m.mem.used : 0
        HStack(spacing: 10) {
            Image(systemName: "checkmark.seal.fill").font(.system(size: 18)).foregroundStyle(.green)
            VStack(alignment: .leading, spacing: 1) {
                Text("All good").font(.callout.weight(.semibold))
                Text("\(fmtBytes(free)) free · room for ~\(m.roomForSessions(sessions)) more AI sessions")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.green.opacity(0.08)))
        .accessibilityElement(children: .combine)
    }
}

struct ToastView: View {
    @EnvironmentObject var m: Monitor
    let toast: Toast
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            Text(toast.text).font(.callout.weight(.medium)).lineLimit(2)
            Spacer(minLength: 4)
            if let title = toast.actionTitle, let action = toast.action {
                Button(title) { action(); m.toast = nil }.controlSize(.small).buttonStyle(.borderedProminent)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 12).fill(.regularMaterial))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.primary.opacity(0.12)))
        .shadow(color: .black.opacity(0.3), radius: 12, y: 4)
        .accessibilityElement(children: .contain)
    }
}

// MARK: - Header

struct HeaderView: View {
    @EnvironmentObject var m: Monitor
    let go: (Screen) -> Void

    var body: some View {
        let s = m.mem
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                Text("\(s.pressurePercent)%")
                    .font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(s.health.color)
                    .help("Memory pressure: how hard macOS is working to find free memory")
                    .accessibilityLabel("Memory pressure \(s.pressurePercent) percent")
                VStack(alignment: .leading, spacing: 2) {
                    Text(s.health.title).font(.headline)
                    Text(subtitle(s)).font(.caption).foregroundStyle(.secondary).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                HStack(spacing: 10) {
                    IconButton(icon: "clock.arrow.circlepath", label: "History") { go(.history) }
                    IconButton(icon: "internaldrive", label: "Disk") { go(.disk) }
                    IconButton(icon: "gearshape", label: "Settings") { go(.settings) }
                }
                .font(.title3)
            }
            Sparkline(values: m.recent, color: s.health.color).frame(height: 34)
                .help("Memory pressure over the last 3 minutes · Apps \(fmtBytes(s.app)) · System \(fmtBytes(s.wired)) · Compressed \(fmtBytes(s.compressed)) of \(fmtBytes(s.total))")
                .accessibilityLabel("Memory pressure, last 3 minutes")
                .accessibilityValue("\(Int(m.recent.first ?? 0)) to \(s.pressurePercent) percent")
            if let freed = m.freed.summary {
                Label(freed, systemImage: "leaf.fill")
                    .font(.caption.weight(.medium)).foregroundStyle(.green)
                    .help("Memory handed back by quitting apps and pausing AI sessions in the last 7 days")
            }
        }
    }

    private func subtitle(_ s: MemorySnapshot) -> String {
        var parts = ["\(fmtBytes(s.used)) of \(fmtBytes(s.total))"]
        if Double(s.swapUsed) > Config.tipSwapUsed { parts.append("\(fmtBytes(s.swapUsed)) on disk") }
        if s.cpuUsage > 70 { parts.append("CPU \(Int(s.cpuUsage))%") }
        return parts.joined(separator: " · ")
    }
}

/// Live memory-pressure graph: a soft filled line, newest reading on the right with a glowing dot.
struct Sparkline: View {
    let values: [Double]
    let color: Color

    var body: some View {
        GeometryReader { geo in
            let pts = points(in: geo.size)
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 6).fill(.quaternary.opacity(0.5))
                if pts.count > 1 {
                    area(pts, height: geo.size.height)
                        .fill(LinearGradient(colors: [color.opacity(0.35), color.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                    line(pts).stroke(color, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                    if let last = pts.last {
                        Circle().fill(color).frame(width: 6, height: 6)
                            .shadow(color: color, radius: 4)
                            .position(last)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 6))
        }
    }

    private func points(in size: CGSize) -> [CGPoint] {
        guard values.count > 1 else { return [] }
        let n = max(values.count, Config.historyLength)
        let step = size.width / CGFloat(n - 1)
        let x0 = CGFloat(n - values.count) * step
        // Fit the range to the data (at least 30 points tall) so a real climb is visible but noise stays flat.
        var lo = max(0, (values.min() ?? 0) - 6), hi = min(100, (values.max() ?? 100) + 6)
        if hi - lo < 30 { let mid = (hi + lo) / 2; lo = max(0, mid - 15); hi = min(100, lo + 30) }
        return values.enumerated().map { i, v in
            let f = CGFloat((min(hi, max(lo, v)) - lo) / (hi - lo))
            return CGPoint(x: x0 + CGFloat(i) * step, y: size.height - 4 - f * (size.height - 8))
        }
    }

    private func line(_ p: [CGPoint]) -> Path {
        Path { path in
            path.move(to: p[0])
            for i in 1..<p.count {
                let mid = CGPoint(x: (p[i - 1].x + p[i].x) / 2, y: (p[i - 1].y + p[i].y) / 2)
                path.addQuadCurve(to: mid, control: p[i - 1])
            }
            path.addLine(to: p[p.count - 1])
        }
    }

    private func area(_ p: [CGPoint], height: CGFloat) -> Path {
        var path = line(p)
        path.addLine(to: CGPoint(x: p[p.count - 1].x, y: height))
        path.addLine(to: CGPoint(x: p[0].x, y: height))
        path.closeSubpath()
        return path
    }
}

struct MemoryBar: View {
    let s: MemorySnapshot
    var body: some View {
        GeometryReader { geo in
            let total = max(Double(s.total), 1)
            let used = min(1, Double(s.used) / total)
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                Capsule().fill(s.health.color.gradient).frame(width: geo.size.width * used)
            }
        }
    }
}

// MARK: - Tips

struct TipCard: View {
    let tip: Tip
    /// On the main screen: one line of detail and a "N more" link, so the card stays small.
    var compact = false
    var more = 0
    var showMore: (() -> Void)? = nil

    var body: some View {
        let tint: Color = tip.urgent ? .orange : .accentColor
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: tip.icon)
                .font(.system(size: 12, weight: .semibold)).foregroundStyle(tint)
                .frame(width: 26, height: 26)
                .background(Circle().fill(tint.opacity(0.15)))
            VStack(alignment: .leading, spacing: 2) {
                Text(tip.title).font(.callout.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                if let d = tip.detail {
                    Text(d).font(.caption).foregroundStyle(.secondary)
                        .lineLimit(compact ? 1 : nil).fixedSize(horizontal: false, vertical: !compact)
                        .help(d)
                }
            }
            Spacer(minLength: 0)
            if let title = tip.actionTitle, let action = tip.action {
                if tip.confirm { ConfirmButton(title: title, action: action) }
                else { Button(title, action: action).controlSize(.small) }
            } else if more > 0, let showMore {
                Button(action: showMore) {
                    Text("+\(more)").font(.caption.weight(.semibold).monospacedDigit())
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(Capsule().fill(.quaternary))
                }
                .buttonStyle(.plain).help("\(more) more tip\(more == 1 ? "" : "s")")
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 12).fill(tint.opacity(0.07)))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(tint.opacity(0.15)))
    }
}

// MARK: - Rows

struct GroupRow: View {
    @EnvironmentObject var m: Monitor
    let group: ProcGroup
    var indent = false
    @State private var expanded = false
    @State private var hovering = false

    init(group: ProcGroup, indent: Bool = false) {
        self.group = group
        self.indent = indent
        if Demo.on {
            _hovering = State(initialValue: Demo.env["MM_HOVER"] == group.id)
            _expanded = State(initialValue: Demo.env["MM_EXPAND"].map { e in
                e.split(separator: ",").contains { $0 == group.id || ($0 == "1" && group.id == "claude-all") } } ?? false)
        }
    }

    private var isParent: Bool { group.kind == .claudeAll }
    private var longChat: Bool {
        group.kind == .claudeSession && (Double(group.memory) > Config.hugeSessionMemory || group.transcriptBytes > Config.hugeTranscript)
    }

    var body: some View {
        VStack(spacing: 1) {
            HStack(spacing: 8) {
                GroupIcon(group: group).frame(width: 22, height: 22).help(helpText)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 5) {
                        Text(group.name).font(.callout.weight(.medium)).lineLimit(1).truncationMode(.middle)
                        if longChat {
                            Text("long chat").font(.system(size: 9, weight: .semibold)).foregroundStyle(.orange)
                                .padding(.horizontal, 5).padding(.vertical, 1)
                                .background(Capsule().fill(Color.orange.opacity(0.15)))
                                .help("A very long conversation keeps a lot in memory. Run /compact in it, or start fresh when this task is done.")
                        }
                    }
                    Text(detailText).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                if isParent {
                    Image(systemName: "chevron.right")
                        .rotationEffect(.degrees(expanded ? 90 : 0))
                        .font(.caption2.weight(.bold)).foregroundStyle(.tertiary)
                }
                Spacer(minLength: 4)
                // On hover the buttons take the memory number's place, so the name never gets squeezed.
                ZStack(alignment: .trailing) {
                    HStack(spacing: 4) {
                        Text(group.memory == 0 && isParent ? "—" : fmtBytes(group.memory))
                            .font(.callout.monospacedDigit().weight(.semibold))
                            .foregroundStyle(memColor)
                    }
                    .opacity(hovering && hasActions ? 0 : 1)
                    if hovering { actions }
                }
                .frame(minWidth: 92, alignment: .trailing)
            }
            .padding(.vertical, 5).padding(.horizontal, 6)
            .padding(.leading, indent ? 22 : 0)
            .background(alignment: .bottomLeading) { shareBar }
            .background(RoundedRectangle(cornerRadius: 6).fill(hovering ? Color.primary.opacity(0.06) : .clear))
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
            .onTapGesture { if isParent { withAnimation(.easeOut(duration: 0.15)) { expanded.toggle() } } }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(group.name), \(fmtBytes(group.memory)), \(group.detail)")
            .accessibilityAddTraits(isParent ? .isButton : [])
            .accessibilityActions { accessibilityActions }

            if isParent && expanded {
                ForEach(group.children) { GroupRow(group: $0, indent: true) }
                ForEach(m.paused.filter { $0.agent == group.agent }) { PausedRow(p: $0) }
            }
        }
    }

    private var detailText: String {
        guard group.kind == .claudeSession, group.mcpCount >= 3 else { return group.detail }
        return group.detail + " · \(group.mcpCount) MCP"
    }

    /// A hairline under the row showing its share of all memory.
    private var shareBar: some View {
        GeometryReader { geo in
            let share = min(1, Double(group.memory) / max(1, Double(m.mem.total)))
            let x0: CGFloat = 36 + (indent ? 22 : 0), width = max(0, geo.size.width - x0 - 6)
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.06))
                Capsule().fill(memColor == .primary ? Color.secondary.opacity(0.4) : memColor.opacity(0.6)).frame(width: width * share)
            }
            .frame(width: width, height: 3)
            .offset(x: x0, y: geo.size.height - 3)
        }
        .opacity(group.kind == .system || group.kind == .claudeSession ? 0 : 1)
        .accessibilityHidden(true)
    }

    private var memColor: Color {
        let m = Double(group.memory)
        return m >= Config.rowAlarmMemory ? .red : m >= Config.rowWarnMemory ? .orange : .primary
    }

    private var helpText: String {
        switch group.kind {
        case .claudeSession:
            var t = group.cwd ?? group.name
            if group.mcpCount > 0 { t += "\n\(group.mcpCount) MCP server\(group.mcpCount == 1 ? "" : "s") · \(fmtBytes(group.mcpMemory))" }
            return t
        case .script: return "PID \(group.rootPid)"
        case .app: return Config.explanations[group.bundleID ?? ""] ?? group.bundlePath ?? group.name
        default: return ""
        }
    }

    private var hasActions: Bool {
        switch group.kind {
        case .app: return m.canQuit(group)
        case .claudeSession, .script: return true
        default: return false
        }
    }

    @ViewBuilder private var actions: some View {
        HStack(spacing: 10) {
            switch group.kind {
            case .app where m.canQuit(group):
                let marked = m.expendable.contains(group.bundleID ?? "-")
                IconButton(icon: marked ? "bolt.fill" : "bolt", label: marked ? "Auto-quit on" : "Auto-quit",
                           tint: marked ? .yellow : .secondary) { m.toggleExpendable(group) }
                IconButton(icon: "arrow.clockwise", label: "Relaunch") { m.relaunch(group) }
                IconButton(icon: "xmark.circle.fill", label: "Quit") { m.quit(group) }
                    .contextMenu { Button("Force Quit") { m.forceQuit(group) } }
            case .claudeSession:
                if longChat {
                    IconButton(icon: "doc.on.clipboard", label: "Copy /compact") {
                        NSPasteboard.general.clearContents(); NSPasteboard.general.setString("/compact", forType: .string)
                        m.show(Toast(text: "Copied /compact. Paste it into the session."))
                    }
                }
                ConfirmButton(title: "Pause") { m.endSession(group) }
                    .help("Stops this session to free its memory. The conversation stays saved, and you can resume it from here in one click. Don't pause a session that's mid-task.")
            case .script where group.id.hasPrefix("vm"):
                IconButton(icon: "info.circle", label: "Can't stop") {}
                    .help("A virtual machine started by an app. Quit or idle that app's feature to free it — stopping it directly can break the app.")
            case .script:
                ConfirmButton(title: "Stop") { m.killScript(group) }
            default:
                EmptyView()
            }
        }
    }

    @ViewBuilder private var accessibilityActions: some View {
        switch group.kind {
        case .claudeAll: Button(expanded ? "Collapse" : "Expand") { expanded.toggle() }
        case .app where m.canQuit(group):
            Button("Quit") { m.quit(group) }
            Button("Relaunch") { m.relaunch(group) }
            Button(m.expendable.contains(group.bundleID ?? "-") ? "Stop auto-quitting" : "Allow auto-quit") { m.toggleExpendable(group) }
        case .claudeSession: Button("Pause") { m.endSession(group) }
        case .script where !group.id.hasPrefix("vm"): Button("Stop") { m.killScript(group) }
        default: EmptyView()
        }
    }
}

/// A session that was paused, with a one-click Resume.
struct PausedRow: View {
    @EnvironmentObject var m: Monitor
    let p: PausedSession
    @State private var hovering = false
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "pause.circle").foregroundStyle(.tertiary).frame(width: 22, height: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(p.title).font(.callout.weight(.medium)).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                Text("paused \(fmtDuration(Date().timeIntervalSince(p.at))) ago · freed \(fmtBytes(p.memory))")
                    .font(.caption).foregroundStyle(.tertiary).lineLimit(1)
            }
            Spacer(minLength: 4)
            Button("Resume") { m.resume(p) }.controlSize(.small)
                .help(p.fromDesktop && p.agent == .claude ? "Opens the Claude app; the session is in its sidebar."
                      : "Opens a terminal in \(p.cwd ?? "its folder") and runs \(p.agent.resumeCommand(p.sessionID))")
        }
        .padding(.vertical, 4).padding(.horizontal, 6).padding(.leading, 22)
        .background(RoundedRectangle(cornerRadius: 6).fill(hovering ? Color.primary.opacity(0.06) : .clear))
        .onHover { hovering = $0 }
        .contextMenu { Button("Forget") { m.forgetPaused(p) } }
        .accessibilityElement(children: .combine)
        .accessibilityAction(named: "Resume") { m.resume(p) }
    }
}

struct GroupIcon: View {
    let group: ProcGroup
    var body: some View {
        switch group.kind {
        case .app:
            if let p = group.bundlePath { Image(nsImage: IconCache.icon(p)).resizable() }
        case .claudeAll:
            if group.agent == .claude { ClawdIcon() } else { CodexIcon() }
        case .claudeSession:
            Group { if group.agent == .codex { CodexIcon() } else { ClawdIcon() } }
                .padding(3).opacity(0.85)
        case .script:
            Image(systemName: "gearshape.2").foregroundStyle(.secondary)
        case .system:
            Image(systemName: "apple.logo").foregroundStyle(.secondary).font(.title3)
        }
    }
}

/// Codex mark: a scalloped cloud outline around a ">_" prompt. Drawn in the text colour, so it works in light and dark.
struct CodexIcon: View {
    var body: some View {
        Canvas { ctx, size in
            let w = min(size.width, size.height), c = CGPoint(x: size.width / 2, y: size.height / 2)
            let lw = w * 0.085
            var cloud = Path()
            let lobes = 9, steps = 180
            for i in 0...steps {
                let t = Double(i) / Double(steps) * 2 * .pi
                let r = w * 0.5 * (0.84 + 0.12 * abs(sin(Double(lobes) * t / 2))) - lw / 2
                let p = CGPoint(x: c.x + r * cos(t - 0.3), y: c.y + r * sin(t - 0.3))
                if i == 0 { cloud.move(to: p) } else { cloud.addLine(to: p) }
            }
            cloud.closeSubpath()
            let style = StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round)
            ctx.stroke(cloud, with: .foreground, style: style)
            var glyph = Path()
            glyph.move(to: CGPoint(x: c.x - w * 0.17, y: c.y - w * 0.15))
            glyph.addLine(to: CGPoint(x: c.x - w * 0.07, y: c.y))
            glyph.addLine(to: CGPoint(x: c.x - w * 0.17, y: c.y + w * 0.15))
            glyph.move(to: CGPoint(x: c.x + w * 0.04, y: c.y + w * 0.13))
            glyph.addLine(to: CGPoint(x: c.x + w * 0.19, y: c.y + w * 0.13))
            ctx.stroke(glyph, with: .foreground, style: style)
        }
        .foregroundStyle(.primary)
        .accessibilityLabel("Codex")
    }
}

@MainActor
enum IconCache {
    private static var cache: [String: NSImage] = [:]
    static func icon(_ path: String) -> NSImage {
        if let i = cache[path] { return i }
        let i = NSWorkspace.shared.icon(forFile: path)
        i.size = NSSize(width: 44, height: 44)
        cache[path] = i
        return i
    }
}

/// Destructive actions need a second click within 3 seconds — no modal dialogs stealing focus.
struct ConfirmButton: View {
    let title: String
    let action: () -> Void
    @State private var armed = false

    var body: some View {
        Button(armed ? "Sure?" : title) {
            if armed { armed = false; action() } else {
                armed = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) { armed = false }
            }
        }
        .controlSize(.small)
        .tint(armed ? .red : nil)
        .buttonStyle(.bordered)
    }
}

enum Screen { case main, history, disk, settings, tips }

struct TrailingIcon: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 3) { configuration.title; configuration.icon.imageScale(.small) }
    }
}

struct ScreenHeader: View {
    let title: String; let close: () -> Void
    var body: some View {
        HStack {
            Button(action: close) { Label("Back", systemImage: "chevron.left") }.buttonStyle(.borderless)
            Spacer(); Text(title).font(.headline); Spacer()
            Color.clear.frame(width: 50, height: 1)
        }
    }
}

// MARK: - History

struct HistoryView: View {
    @EnvironmentObject var m: Monitor
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ScreenHeader(title: "Last 24 hours", close: close)
            let pts = m.history.points
            if pts.count < 2 {
                Text("Collecting — the graph fills in over the next hour.").font(.callout).foregroundStyle(.secondary)
            } else {
                HistoryChart(points: pts).frame(height: 110)
                HStack {
                    Text(pts.first!.t, style: .time); Spacer(); Text("now")
                }.font(.caption2).foregroundStyle(.secondary)
            }
            Text("What happened (last 7 days)").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            let events = Array(m.history.events.reversed())
            if events.isEmpty {
                Text("Nothing notable yet. Lag, big jumps and actions show up here.").font(.callout).foregroundStyle(.secondary)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(Array(events.enumerated()), id: \.element.id) { i, e in
                            if i == 0 || !Calendar.current.isDate(e.t, inSameDayAs: events[i - 1].t) {
                                Text(dayTitle(e.t)).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                                    .padding(.top, i == 0 ? 0 : 6)
                            }
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: icon(e.kind)).foregroundStyle(color(e.kind)).frame(width: 14)
                                Text(e.t, style: .time).font(.caption.monospacedDigit()).foregroundStyle(.secondary).frame(width: 58, alignment: .leading)
                                Text(e.text).font(.caption).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                .frame(maxHeight: 330)
            }
        }
    }
    private func dayTitle(_ d: Date) -> String {
        let c = Calendar.current
        if c.isDateInToday(d) { return "Today" }
        if c.isDateInYesterday(d) { return "Yesterday" }
        return d.formatted(.dateTime.weekday(.wide).month().day())
    }
    private func icon(_ k: String) -> String { ["lag": "tortoise.fill", "ok": "checkmark.circle", "jump": "arrow.up.right", "action": "hand.tap"][k] ?? "circle" }
    private func color(_ k: String) -> Color { ["lag": .red, "ok": .green, "jump": .orange][k] ?? .secondary }
}

struct HistoryChart: View {
    let points: [HistoryPoint]
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let t0 = points.first!.t.timeIntervalSince1970, span = max(points.last!.t.timeIntervalSince1970 - t0, 1)
            let xy = points.map { CGPoint(x: w * CGFloat(($0.t.timeIntervalSince1970 - t0) / span), y: h * (1 - CGFloat($0.pressure) / 100)) }
            ZStack(alignment: .topLeading) {
                ForEach(Array(points.enumerated()), id: \.offset) { i, p in
                    if p.swapIn > Config.thrashingSwapReadRate {
                        Rectangle().fill(Color.red.opacity(0.18)).frame(width: max(2, w / CGFloat(points.count)), height: h).offset(x: xy[i].x)
                    }
                }
                Path { path in path.move(to: CGPoint(x: 0, y: h)); xy.forEach { path.addLine(to: $0) }; path.addLine(to: CGPoint(x: w, y: h)) }
                    .fill(Color.accentColor.opacity(0.15))
                Path { path in path.move(to: xy[0]); xy.dropFirst().forEach { path.addLine(to: $0) } }
                    .stroke(Color.accentColor, lineWidth: 1.5)
            }
        }
        .background(RoundedRectangle(cornerRadius: 6).fill(.quaternary.opacity(0.4)))
        .help("Memory pressure. Red bands = lag (reading lots back from disk).")
    }
}

// MARK: - Disk

struct DiskView: View {
    let close: () -> Void
    @State private var items: [DiskItem]?
    @State private var trashed: Set<String> = []
    @State private var freed: UInt64 = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ScreenHeader(title: "Free up disk space", close: close)
            Text("Swap lives on disk, so a nearly full disk makes lag worse. These are the biggest items in Downloads, Movies, Desktop and developer caches. Removing moves them to the Trash.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if let items {
                if items.isEmpty { Text("Nothing big found. 👍").font(.callout) }
                ScrollView {
                    VStack(spacing: 2) {
                        ForEach(items.filter { !trashed.contains($0.id) }) { item in
                            HStack {
                                Image(nsImage: NSWorkspace.shared.icon(forFile: item.url.path)).resizable().frame(width: 20, height: 20)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.url.lastPathComponent).font(.callout).lineLimit(1).truncationMode(.middle)
                                    Text(item.url.deletingLastPathComponent().path.replacingOccurrences(of: NSHomeDirectory(), with: "~"))
                                        .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer()
                                Text(fmtBytes(item.size)).font(.callout.monospacedDigit())
                                IconButton(icon: "magnifyingglass", label: "Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([item.url]) }
                                ConfirmButton(title: "Trash") {
                                    DiskScanner.trash(item) { ok in if ok { trashed.insert(item.id); freed += item.size } }
                                }
                            }
                            .padding(.vertical, 3)
                        }
                    }
                }
                .frame(maxHeight: 320)
                if freed > 0 { Text("\(fmtBytes(freed)) moved to the Trash — empty it to get the space back.").font(.caption).foregroundStyle(.green) }
            } else {
                HStack { ProgressView().controlSize(.small); Text("Looking for big files…").font(.callout).foregroundStyle(.secondary) }
            }
        }
        .task {
            guard items == nil else { return }
            items = Demo.on ? Demo.diskItems : await Task.detached(priority: .utility) { DiskScanner.scan() }.value
        }
    }
}

/// A symbol that shows its name in a floating pill while you point at it. The pill floats over the content,
/// so nothing moves and the panel never changes size.
struct IconButton: View {
    enum Pill { case left, above }
    let icon: String; let label: String
    var tint: Color = .secondary
    var pill: Pill = .left
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Image(systemName: icon).padding(2).contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .foregroundStyle(hover ? Color.primary : tint)
        .accessibilityLabel(label)
        .overlay(alignment: pill == .left ? .trailing : .top) {
            if hover {
                Text(label)
                    .font(.caption.weight(.medium)).fixedSize()
                    .padding(.horizontal, 7).padding(.vertical, 3)
                    .background(Capsule().fill(Color(nsColor: .windowBackgroundColor)))
                    .overlay(Capsule().stroke(Color.primary.opacity(0.15)))
                    .shadow(color: .black.opacity(0.25), radius: 3, y: 1)
                    .alignmentGuide(.trailing) { d in d[.leading] - 4 }   // left: sits just left of the symbol
                    .alignmentGuide(.top) { d in d[.bottom] + 4 }         // above: sits just over it
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
        .zIndex(hover ? 1 : 0)
        .onHover { h in withAnimation(.easeOut(duration: 0.1)) { hover = h } }
    }
}

/// Claw'd, Claude Code's pixel mascot, drawn as a 12×8 pixel grid so it stays crisp at any size.
struct ClawdIcon: View {
    private static let rows = [
        "..########..",
        "..#B####B#..",
        "############",
        "############",
        "..########..",
        "..########..",
        "..#.#..#.#..",
        "..#.#..#.#..",
    ]
    var body: some View {
        Canvas { ctx, size in
            let cell = min(size.width / 12, size.height / 8)
            let x0 = (size.width - cell * 12) / 2, y0 = (size.height - cell * 8) / 2
            for (y, row) in Self.rows.enumerated() {
                for (x, ch) in row.enumerated() where ch != "." {
                    let r = CGRect(x: x0 + CGFloat(x) * cell, y: y0 + CGFloat(y) * cell, width: cell + 0.5, height: cell + 0.5)
                    ctx.fill(Path(r), with: .color(ch == "B" ? .black : Color(red: 0.85, green: 0.47, blue: 0.34)))
                }
            }
        }
        .accessibilityLabel("Claude Code")
    }
}

/// Demo-only switch that looks like an active macOS switch even when the window isn't focused (for screenshots).
struct DemoSwitch: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Capsule().fill(configuration.isOn ? Color.accentColor : Color.primary.opacity(0.2))
            .frame(width: 32, height: 19)
            .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                Circle().fill(.white).frame(width: 16, height: 16).padding(1.5).shadow(color: .black.opacity(0.25), radius: 1, y: 0.5)
            }
            .onTapGesture { configuration.isOn.toggle() }
    }
}
