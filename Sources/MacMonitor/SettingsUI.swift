import AppKit
import SwiftUI

// MARK: - Small building blocks

/// A value shown as accent-coloured text; click it to pick another. Reads like part of the sentence around it.
struct ValueMenu<T: Hashable>: View {
    let options: [(T, String)]
    @Binding var value: T

    var body: some View {
        Menu {
            ForEach(options.indices, id: \.self) { i in
                Button { value = options[i].0 } label: {
                    if options[i].0 == value { Label(options[i].1, systemImage: "checkmark") } else { Text(options[i].1) }
                }
            }
        } label: {
            Text(options.first { $0.0 == value }?.1 ?? "—")
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.visible)
        .fixedSize()
        .tint(.accentColor)
    }
}

/// A rounded square with a white symbol, like System Settings.
struct IconTile: View {
    let icon: String; let color: Color
    var size: CGFloat = 24
    var body: some View {
        Image(systemName: icon)
            .font(.system(size: size * 0.5, weight: .semibold)).foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(RoundedRectangle(cornerRadius: size * 0.26).fill(color.gradient))
            .accessibilityHidden(true)
    }
}

/// The on/off switch used everywhere (demo captures draw it "active" even when the window isn't).
struct SettingSwitch: View {
    let title: String
    @Binding var isOn: Bool
    var body: some View {
        if Demo.on {
            Toggle(title, isOn: $isOn).labelsHidden().toggleStyle(DemoSwitch())
        } else {
            Toggle(title, isOn: $isOn).labelsHidden().toggleStyle(.switch).controlSize(.small)
        }
    }
}

/// A rounded group of rows with thin separators.
struct Card<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.primary.opacity(0.045)))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.primary.opacity(0.07)))
    }
}

struct CardDivider: View {
    var body: some View { Divider().padding(.leading, 46) }
}

/// One feature: icon, name, a one-line summary of how it's set up, and a switch. Click it to see its options.
struct FeatureRow<Extra: View>: View {
    let icon: String; let color: Color
    let title: String; let summary: String
    @Binding var isOn: Bool
    @Binding var expanded: Bool
    @ViewBuilder let extra: Extra

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                IconTile(icon: icon, color: isOn ? color : .gray)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.callout.weight(.medium))
                    Text(isOn ? summary : "Off").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 6)
                Image(systemName: "chevron.right").font(.caption2.weight(.bold)).foregroundStyle(.tertiary)
                    .rotationEffect(.degrees(expanded ? 90 : 0))
                    .opacity(isOn ? 1 : 0)
                SettingSwitch(title: title, isOn: $isOn)
            }
            .padding(.horizontal, 10).padding(.vertical, 9)
            .contentShape(Rectangle())
            .onTapGesture { if isOn { withAnimation(.easeOut(duration: 0.15)) { expanded.toggle() } } }
            .accessibilityElement(children: .combine)
            .accessibilityAction(named: expanded ? "Hide options" : "Show options") { expanded.toggle() }

            if isOn && expanded {
                VStack(alignment: .leading, spacing: 8) { extra }
                    .font(.callout)
                    .padding(.leading, 46).padding(.trailing, 10).padding(.bottom, 11)
                    .transition(.opacity)
            }
        }
    }
}

/// A plain row: icon, title, and a control on the right.
struct PlainRow<Control: View>: View {
    let icon: String; let color: Color; let title: String
    var detail: String? = nil
    @ViewBuilder let control: Control
    var body: some View {
        HStack(spacing: 12) {
            IconTile(icon: icon, color: color)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.callout.weight(.medium))
                if let detail { Text(detail).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 6)
            control
        }
        .padding(.horizontal, 10).padding(.vertical, 9)
    }
}

/// Gentle · Balanced · Aggressive.
struct PresetPicker: View {
    @EnvironmentObject var m: Monitor
    var body: some View {
        HStack(spacing: 8) {
            ForEach(Preset.allCases) { p in
                let on = m.preset == p
                Button { withAnimation(.easeOut(duration: 0.15)) { m.apply(p) } } label: {
                    VStack(spacing: 4) {
                        Image(systemName: on ? p.icon + ".fill" : p.icon).font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(on ? Color.accentColor : .secondary)
                        Text(p.name).font(.callout.weight(.semibold))
                        Text(p.blurb).font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 10).padding(.horizontal, 4)
                    .background(RoundedRectangle(cornerRadius: 12).fill(on ? Color.accentColor.opacity(0.14) : Color.primary.opacity(0.045)))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(on ? Color.accentColor.opacity(0.7) : Color.primary.opacity(0.07), lineWidth: on ? 1.5 : 1))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(p.name) preset: \(p.blurb)")
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}

/// Text tabs with a sliding underline.
struct TabPills: View {
    let titles: [String]
    @Binding var selection: Int
    @Namespace private var ns
    var body: some View {
        HStack(spacing: 4) {
            ForEach(titles.indices, id: \.self) { i in
                Button { withAnimation(.easeOut(duration: 0.18)) { selection = i } } label: {
                    Text(titles[i]).font(.callout.weight(selection == i ? .semibold : .regular))
                        .foregroundStyle(selection == i ? .primary : .secondary)
                        .padding(.horizontal, 12).padding(.vertical, 5)
                        .background {
                            if selection == i { Capsule().fill(Color.primary.opacity(0.09)).matchedGeometryEffect(id: "tab", in: ns) }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == i ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Capsule().fill(Color.primary.opacity(0.04)))
    }
}

// MARK: - Settings

struct SettingsView: View {
    @EnvironmentObject var m: Monitor
    let close: () -> Void

    @AppStorage("stepAwayMinutes") private var stepAwayMinutes = 15.0
    @AppStorage("claudeRestartAboveGB") private var restartAboveGB = 1.5
    @AppStorage("alertEveryMinutes") private var alertEveryMinutes = 15.0
    @AppStorage("lagSensitivity") private var lagSensitivity = 1
    @AppStorage("updateSpeed") private var updateSpeed = 1
    @AppStorage("hideBelowMB") private var hideBelowMB = 15.0
    @AppStorage("unusedAppHours") private var unusedAppHours = 3.0
    @State private var tab = Demo.env["MM_TAB"].flatMap(Int.init) ?? 0
    @State private var open: String? = Demo.on ? Demo.env["MM_OPEN"] ?? "pause" : nil
    @State private var disabledTips = Prefs.disabledTips
    @State private var confirmReset = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ScreenHeader(title: "Settings", close: close)
            HStack { Spacer(); TabPills(titles: ["Automatic", "General", "Advanced"], selection: $tab); Spacer() }
            ScrollView {
                Group {
                    switch tab {
                    case 0: automatic
                    case 1: general
                    default: advanced
                    }
                }
                .padding(.bottom, 4)
            }
            .frame(maxHeight: 440)
            .fixedSize(horizontal: false, vertical: true)
            footer
        }
        .onChange(of: hideBelowMB) { m.settingsChanged() }
        .onChange(of: lagSensitivity) { m.settingsChanged() }
        .onChange(of: unusedAppHours) { m.settingsChanged() }
    }

    private func expanded(_ id: String) -> Binding<Bool> {
        Binding(get: { open == id }, set: { open = $0 ? id : nil })
    }

    // MARK: Automatic

    private var automatic: some View {
        VStack(alignment: .leading, spacing: 12) {
            PresetPicker()
            Card {
                FeatureRow(icon: "pause.fill", color: .orange, title: "Pause idle AI sessions",
                           summary: m.smartPause ? "Only when memory is tight" : "After \(m.autoPauseMinutes) min idle · keeps newest \(m.keepRecentSessions)",
                           isOn: $m.autoPauseEnabled, expanded: expanded("pause")) {
                    HStack(spacing: 4) {
                        Text("Pause a session when it's idle for")
                        ValueMenu(options: Config.autoPauseChoices.map { ($0, "\($0) min") } + [(-1, "memory is tight")],
                                  value: Binding(get: { m.smartPause ? -1 : m.autoPauseMinutes },
                                                 set: { if $0 < 0 { m.smartPause = true } else { m.smartPause = false; m.autoPauseMinutes = $0 } }))
                    }
                    HStack(spacing: 4) {
                        Text("Always keep my newest")
                        ValueMenu(options: (0...5).map { ($0, "\($0)") }, value: $m.keepRecentSessions)
                    }
                    Toggle("Include sessions in a terminal", isOn: $m.pauseTerminalSessions).toggleStyle(.checkbox)
                    Text("Claude Code and Codex. Conversations stay saved, and sessions running something are never paused.")
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    preview(m.pausePreview.count == 0 ? "Right now: nothing would be paused"
                            : "Right now: would pause \(m.pausePreview.count) session\(m.pausePreview.count == 1 ? "" : "s") · \(fmtBytes(m.pausePreview.memory))")
                }
                CardDivider()
                FeatureRow(icon: "arrow.clockwise", color: .purple, title: "Restart Claude when I step away",
                           summary: "After \(Int(stepAwayMinutes)) min away, if over \(String(format: "%g", restartAboveGB)) GB",
                           isOn: $m.nightlyClaudeRestart, expanded: expanded("restart")) {
                    HStack(spacing: 4) {
                        Text("When I've been away")
                        ValueMenu(options: [10.0, 15, 30, 60].map { ($0, "\(Int($0)) min") }, value: $stepAwayMinutes)
                    }
                    HStack(spacing: 4) {
                        Text("and the Claude app uses over")
                        ValueMenu(options: [1.0, 1.5, 2, 3].map { ($0, String(format: "%g GB", $0)) }, value: $restartAboveGB)
                    }
                    Text("Its window only shrinks on a restart. Sessions stay in the sidebar.")
                        .font(.caption).foregroundStyle(.secondary)
                    if let claude = m.rows.first(where: { $0.bundleID == "com.anthropic.claudefordesktop" }) {
                        preview("Right now: Claude is using \(fmtBytes(claude.memory))")
                    }
                }
                CardDivider()
                FeatureRow(icon: "bolt.fill", color: .yellow, title: "Quit ⚡ apps automatically",
                           summary: m.expendable.isEmpty ? "No apps picked yet" : m.expendable.sorted().map(appName).joined(separator: ", "),
                           isOn: $m.guardEnabled, expanded: expanded("guard")) {
                    AppChips()
                    Text("Only when memory is critical. Biggest first, never the app you're using.").font(.caption).foregroundStyle(.secondary)
                }
                CardDivider()
                FeatureRow(icon: "bell.fill", color: .red, title: "Warn me when memory runs out",
                           summary: "At most every \(Int(alertEveryMinutes)) min",
                           isOn: $m.alertsEnabled, expanded: expanded("alerts")) {
                    HStack(spacing: 4) {
                        Text("Remind me at most every")
                        ValueMenu(options: [15.0, 30, 60, 120].map { ($0, "\(Int($0)) min") }, value: $alertEveryMinutes)
                    }
                }
            }
        }
    }

    private func preview(_ text: String) -> some View {
        Label(text, systemImage: "eye").font(.caption.weight(.medium)).foregroundStyle(.secondary)
            .padding(.horizontal, 8).padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 7).fill(Color.primary.opacity(0.05)))
    }

    // MARK: General

    private var general: some View {
        Card {
            PlainRow(icon: "power", color: .gray, title: "Open at login") {
                SettingSwitch(title: "Open at login", isOn: Binding(get: { m.launchAtLogin }, set: { m.launchAtLogin = $0 }))
            }
            CardDivider()
            PlainRow(icon: "menubar.rectangle", color: .blue, title: "Menu bar shows") {
                ValueMenu(options: [("percent", "Pressure %"), ("graph", "Graph + %"), ("free", "Memory free"), ("lag", "Lag"), ("dot", "Dot only")],
                          value: $m.menuBarStyle)
            }
            CardDivider()
            PlainRow(icon: "keyboard", color: .gray, title: "Open from anywhere", detail: "Right-click the menu bar item for quick actions.") {
                Text("⌥⌘M").font(.callout.monospaced()).foregroundStyle(.secondary)
            }
            CardDivider()
            PlainRow(icon: "arrow.down.circle.fill", color: .green, title: "Updates",
                     detail: m.updateStatus ?? (m.updateCheckDays == 0 ? "Never goes online on its own." : "Only asks GitHub for the latest version.")) {
                HStack(spacing: 8) {
                    ValueMenu(options: [(0, "Never"), (1, "Daily"), (7, "Weekly")], value: $m.updateCheckDays)
                    if let u = m.updateAvailable {
                        Button("Install \(u.version)") { m.installUpdate() }.controlSize(.small).buttonStyle(.borderedProminent)
                    } else {
                        Button("Check") { m.checkForUpdates(manual: true) }.controlSize(.small)
                    }
                }
            }
        }
    }

    // MARK: Advanced

    private var advanced: some View {
        VStack(alignment: .leading, spacing: 12) {
            Card {
                segmented("Lag sensitivity", "How quickly the menu bar turns orange or red.", $lagSensitivity, ["Relaxed", "Normal", "Sensitive"])
                CardDivider()
                segmented("Update speed", "How often apps are measured while the panel is closed.", $updateSpeed, ["Battery saver", "Normal", "Fast"])
                CardDivider()
                PlainRow(icon: "eye.slash", color: .gray, title: "Hide items smaller than") {
                    ValueMenu(options: [15.0, 50, 100, 250].map { ($0, "\(Int($0)) MB") }, value: $hideBelowMB)
                }
                CardDivider()
                PlainRow(icon: "moon.zzz.fill", color: .indigo, title: "Suggest quitting apps unused for") {
                    ValueMenu(options: [(0.0, "Never"), (1.0, "1 h"), (3.0, "3 h"), (6.0, "6 h")], value: $unusedAppHours)
                }
            }
            DisclosureGroup {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Prefs.tipKinds, id: \.id) { kind in
                        Toggle(kind.name, isOn: Binding(
                            get: { !disabledTips.contains(kind.id) },
                            set: { on in
                                if on { disabledTips.remove(kind.id) } else { disabledTips.insert(kind.id) }
                                UserDefaults.standard.set(Array(disabledTips), forKey: "disabledTips")
                                m.settingsChanged()
                            }))
                        .toggleStyle(.checkbox)
                    }
                }
                .padding(.top, 6)
            } label: { Text("Tips to show").font(.callout.weight(.medium)) }
            if !m.actionLog.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Recent actions").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    ForEach(m.actionLog, id: \.self) { Text($0).font(.caption.monospaced()).foregroundStyle(.secondary) }
                }
            }
        }
    }

    private func segmented(_ title: String, _ detail: String, _ value: Binding<Int>, _ names: [String]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.callout.weight(.medium))
            Picker(title, selection: value) { ForEach(names.indices, id: \.self) { Text(names[$0]).tag($0) } }
                .labelsHidden().pickerStyle(.segmented).controlSize(.small)
            Text(detail).font(.caption).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 10).padding(.vertical, 9)
    }

    // MARK: Footer

    private var footer: some View {
        HStack(spacing: 14) {
            IconButton(icon: "doc.on.clipboard", label: "Copy diagnostics", pill: .above) { m.copyDiagnostics() }
            IconButton(icon: "bubble.left", label: "Send feedback", pill: .above) {
                NSWorkspace.shared.open(URL(string: "https://github.com/\(Updates.repo)/issues/new/choose")!)
            }
            IconButton(icon: "arrow.counterclockwise", label: confirmReset ? "Click again to reset" : "Reset to defaults",
                       tint: confirmReset ? .red : .secondary, pill: .above) {
                if confirmReset {
                    confirmReset = false
                    m.resetSettings(); disabledTips = []
                    stepAwayMinutes = 15; restartAboveGB = 1.5; alertEveryMinutes = 15
                    lagSensitivity = 1; updateSpeed = 1; hideBelowMB = 15; unusedAppHours = 3
                } else {
                    confirmReset = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { confirmReset = false }
                }
            }
            Spacer()
            Text("v\(Updates.current)").font(.caption2).foregroundStyle(.tertiary)
            IconButton(icon: "power", label: "Quit Mac Memory Monitor", pill: .above) { NSApp.terminate(nil) }
        }
        .font(.callout)
        .padding(.top, 2)
    }
}

func appName(_ id: String) -> String {
    guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return id }
    return FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
}

/// The ⚡ apps as chips with their real icons, plus "Add app" listing what's running.
struct AppChips: View {
    @EnvironmentObject var m: Monitor
    var body: some View {
        let picked = m.expendable.sorted()
        let candidates = m.rows.filter { $0.kind == .app && !m.expendable.contains($0.bundleID ?? "") && $0.bundleID != nil }
        FlowLayout(spacing: 6) {
            ForEach(picked, id: \.self) { id in
                HStack(spacing: 5) {
                    if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) {
                        Image(nsImage: IconCache.icon(url.path)).resizable().frame(width: 16, height: 16)
                    }
                    Text(appName(id)).font(.caption.weight(.medium))
                    Button { m.expendable.remove(id) } label: { Image(systemName: "xmark").font(.system(size: 8, weight: .bold)) }
                        .buttonStyle(.plain).foregroundStyle(.secondary).accessibilityLabel("Remove \(appName(id))")
                }
                .padding(.leading, 5).padding(.trailing, 8).padding(.vertical, 4)
                .background(Capsule().fill(Color.primary.opacity(0.08)))
            }
            Menu {
                if candidates.isEmpty { Text("No other apps running") }
                ForEach(candidates) { g in Button(g.name) { m.expendable.insert(g.bundleID!) } }
            } label: { Label("Add app", systemImage: "plus") }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                .font(.caption.weight(.medium))
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(Capsule().strokeBorder(Color.primary.opacity(0.18), style: StrokeStyle(lineWidth: 1, dash: [3, 2])))
        }
    }
}

/// Wraps its children onto new lines, like text.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(proposal.width ?? 300, subviews)
        return CGSize(width: proposal.width ?? 300, height: rows.last.map { $0.y + $0.h } ?? 0)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for r in arrange(bounds.width, subviews) {
            for (i, x) in zip(r.items, r.xs) {
                subviews[i].place(at: CGPoint(x: bounds.minX + x, y: bounds.minY + r.y), proposal: .unspecified)
            }
        }
    }
    private func arrange(_ width: CGFloat, _ subviews: Subviews) -> [(items: [Int], xs: [CGFloat], y: CGFloat, h: CGFloat)] {
        var rows: [(items: [Int], xs: [CGFloat], y: CGFloat, h: CGFloat)] = []
        var x: CGFloat = 0, y: CGFloat = 0, h: CGFloat = 0, items: [Int] = [], xs: [CGFloat] = []
        for (i, v) in subviews.enumerated() {
            let s = v.sizeThatFits(.unspecified)
            if x > 0 && x + s.width > width { rows.append((items, xs, y, h)); y += h + spacing; x = 0; h = 0; items = []; xs = [] }
            items.append(i); xs.append(x); x += s.width + spacing; h = max(h, s.height)
        }
        if !items.isEmpty { rows.append((items, xs, y, h)) }
        return rows
    }
}

// MARK: - First run

struct OnboardingView: View {
    @EnvironmentObject var m: Monitor
    @State private var step = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 5) {
                ForEach(0..<3) { i in Capsule().fill(i == step ? Color.accentColor : Color.primary.opacity(0.15)).frame(width: i == step ? 18 : 6, height: 6) }
                Spacer()
                Text("\(step + 1) of 3").font(.caption).foregroundStyle(.secondary)
            }
            .animation(.easeOut(duration: 0.2), value: step)
            switch step {
            case 0:
                Text("Keep your Mac fast").font(.title2.weight(.bold))
                Text("The number in your menu bar shows how close your Mac is to running out of memory, which is what makes it lag.")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 8) {
                    legend(.green, "Plenty of memory")
                    legend(.orange, "Under strain: closing something helps")
                    legend(.red, "Out of memory: this is the lag you feel")
                }
                Label("Hover any app to quit, restart or pause it.", systemImage: "cursorarrow.rays")
                    .font(.callout).foregroundStyle(.secondary)
            case 1:
                Text("How hands-on should it be?").font(.title2.weight(.bold))
                Text("It can pause AI coding sessions (Claude Code, Codex) you've left idle. Conversations stay saved and resume in one click.")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                PresetPicker()
                Text("You can fine-tune everything later in Settings.").font(.caption).foregroundStyle(.secondary)
            default:
                Text("Last thing").font(.title2.weight(.bold))
                Card {
                    PlainRow(icon: "power", color: .gray, title: "Open at login") {
                        SettingSwitch(title: "Open at login", isOn: Binding(get: { m.launchAtLogin }, set: { m.launchAtLogin = $0 }))
                    }
                    CardDivider()
                    PlainRow(icon: "bell.fill", color: .red, title: "Warn me when memory runs out") {
                        SettingSwitch(title: "Warn me when memory runs out", isOn: $m.alertsEnabled)
                    }
                }
                Text("Press ⌥⌘M anywhere to open this panel. Everything stays on your Mac.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                if step > 0 { Button("Back") { step -= 1 } }
                Spacer()
                Button(step < 2 ? "Next" : "Start") { if step < 2 { step += 1 } else { m.onboarded = true } }
                    .keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent)
            }
        }
        .onAppear { if m.preset == nil && !m.onboarded { m.apply(.balanced) } }
    }

    private func legend(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 10) { Circle().fill(c).frame(width: 10, height: 10); Text(t).font(.callout) }
    }
}
