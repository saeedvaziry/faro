import SwiftUI
import UniformTypeIdentifiers
import UsageCore

struct SettingsPages: View {
    @Bindable var store: UsageStore
    let page: Page
    @State private var review: String?
    @State private var drag = RowDrag()
    @State private var tool = ""
    @State private var copied: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch page {
            case .settings: settings
            case .scripts: scripts
            case .provider(let id): if let p = store.provider(id) { providerSettings(p) }
            default: EmptyView()
            }
        }
    }

    @ViewBuilder private var settings: some View {
        SectionHeading(title: "General", first: true)
        Card {
            CardRow("Percentages") {
                Picker("Percentages", selection: $store.preferences.remaining) {
                    Text("Used").tag(false)
                    Text("Left").tag(true)
                }.labelsHidden().pickerStyle(.segmented).fixedSize()
            }
            Divider()
            SwitchRow(title: "Color bars by pace", isOn: $store.preferences.paceColors)
            Divider()
            SwitchRow(title: "Alert when a tool will run out", isOn: Binding(
                get: { store.preferences.alerts }, set: { store.setAlerts($0) }))
            Divider()
            CardRow("Alert at") {
                Picker("Alert at", selection: Binding(
                    get: { store.preferences.alertAt }, set: { store.setAlertAt($0) })) {
                    Text("Never").tag(Int?.none)
                    ForEach([50, 75, 80, 90, 95], id: \.self) { used in
                        Text(store.preferences.remaining ? "\(100 - used)% left" : "\(used)% used").tag(Int?.some(used))
                    }
                }.labelsHidden().buttonSizing(.flexible).frame(width: 124)
            }
            Divider()
            CardRow("Refresh") {
                Picker("Refresh", selection: $store.preferences.minutes) {
                    Text("Manually").tag(0)
                    ForEach([5, 15, 30, 60], id: \.self) { Text("Every \($0) min").tag($0) }
                }.labelsHidden().buttonSizing(.flexible).frame(width: 124)
            }
            Divider()
            CardRow("Open menu") {
                if store.preferences.shortcut != nil && !store.recording {
                    Button { store.applyShortcut(nil) } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                    }.buttonStyle(.plain).help("Remove shortcut").accessibilityLabel("Remove shortcut")
                }
                Button {
                    if store.recording { store.cancelRecording() } else { store.record() }
                } label: {
                    Text(store.recording ? "Press keys…" : store.preferences.shortcut?.label ?? "Record")
                        .frame(width: 104)
                }.controlSize(.small)
            }
        }
        SectionHeading(title: "Menu bar")
        Card {
            SwitchRow(title: "Show icons", isOn: $store.preferences.menuBarIcons)
        }
        if Updates.shared.isAvailable {
            SectionHeading(title: "Updates")
            Card {
                SwitchRow(title: "Download updates automatically", isOn: Binding(
                    get: { Updates.shared.downloadsAutomatically }, set: { Updates.shared.setDownloadsAutomatically($0) }))
                Divider()
                CardRow("Version \(Updates.shared.version)") {
                    Button("Check Now") { Updates.shared.check() }.controlSize(.small)
                        .disabled(!Updates.shared.canCheck)
                }
            }
        }

        if let message = store.shortcutError ?? store.alertError { Caption(message) }

        SectionHeading(title: "Providers", detail: "Drag to reorder")
        Card {
            ForEach(store.active) { p in
                if p.id != store.active.first?.id { Divider().opacity(drag.active ? 0 : 1) }
                providerRow(p)
            }
        }
        .coordinateSpace(name: RowDrag.space)
    }

    /// Handle, icon, name, where it shows, chevron, switch: the trailing parts end at one edge in every row.
    private func providerRow(_ p: Provider) -> some View {
        HStack(spacing: Theme.gap) {
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 11, weight: .medium)).foregroundStyle(.tertiary)
                // The whole strip grabs the row, not only the lines.
                .frame(width: 14).frame(maxHeight: .infinity)
                .padding(.horizontal, 3).contentShape(.rect)
                .help("Drag to reorder").accessibilityHidden(true)
            Button { if !drag.suppressesClick { store.push(.provider(p.id)) } } label: {
                CardRow(p.name, provider: p) {
                    Text(summary(p)).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
                    Chevron()
                }
                .contentShape(.rect)
            }.buttonStyle(RowButtonStyle()).help("Choose what \(p.name) shows")
            Toggle("Use \(p.name)", isOn: Binding(get: { !store.preferences.disabled.contains(p.id) },
                                                 set: { store.setEnabled($0, p) }))
                .labelsHidden().toggleStyle(AccentSwitch())
        }
        .fixedSize(horizontal: false, vertical: true)
        .contentShape(.rect)
        .reorderable(p, in: store.active.map(\.id), drag: drag, store: store, radius: 10, inset: Theme.pad)
    }

    /// Where a provider shows, in a few words.
    private func summary(_ p: Provider) -> String {
        if store.readings[p.id]?.issue?.hasSuffix("not found") == true { return "Not installed" }
        if store.preferences.disabled.contains(p.id) { return "Off" }
        let usage = store.readings[p.id]?.usage
        let bar = Slot.limits(store.preferences.menuBarSlots(p.id), in: usage, now: .now)
            .map { Slot.title($0.id, in: usage) }
        if !bar.isEmpty { return bar.joined(separator: ", ") }
        return store.preferences.overviewSlots(p.id).isEmpty ? "Hidden" : "Overview only"
    }

    /// One row per window, with a switch for the menu bar and one for the overview.
    @ViewBuilder private func providerSettings(_ p: Provider) -> some View {
        let usage = store.readings[p.id]?.usage
        let ids = [Slot.urgent] + (usage?.limits.map(\.id) ?? [])
        SectionHeading(title: "Window", first: true) {
            ColumnTitle("Menu bar")
            ColumnTitle("Overview")
        }
        Card {
            ForEach(ids, id: \.self) { id in
                if id != ids.first { Divider() }
                let title = Slot.title(id, in: usage)
                CardRow(title, subtitle: id == Slot.urgent ? "Follows the tightest window" : nil) {
                    ColumnSwitch("\(title) in menu bar", isOn: store.showing(p.id, id, in: .menuBar))
                    ColumnSwitch("\(title) in overview", isOn: store.showing(p.id, id, in: .overview))
                }
            }
        }
        if usage == nil { Caption("\(p.name)’s other windows appear here after its first reading.") }

        SectionHeading(title: "Alerts")
        Card {
            CardRow("Alerts") {
                if !store.alertsOn {
                    Text("Off in Settings").font(.system(size: 12)).foregroundStyle(.secondary)
                }
                Toggle("Alerts", isOn: Binding(
                    get: { store.alertsOn && !store.preferences.mutedAlerts.contains(p.id) },
                    set: { on in
                        if on { store.preferences.mutedAlerts.remove(p.id) }
                        else { store.preferences.mutedAlerts.insert(p.id) }
                    }))
                .labelsHidden().toggleStyle(AccentSwitch()).disabled(!store.alertsOn)
            }
        }
    }

    @ViewBuilder private var scripts: some View {
        // In a card like the sections below, so the buttons sit inside the same edges as their rows.
        Card {
            VStack(alignment: .leading, spacing: 8) {
                Text("Every provider is a .lua file in the providers folder. Enable only scripts you trust: they can run commands as you.")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Button("Open folder", systemImage: "folder") { NSWorkspace.shared.open(store.scripts) }
                    Spacer()
                    Button("Reload", systemImage: "arrow.clockwise") { review = nil; store.reload() }.disabled(store.busy)
                }.controlSize(.small)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, Theme.pad)
        }
        ForEach(store.catalog.issues, id: \.self) { Caption($0) }

        let custom = store.ordered.filter { !Catalog.isShipped($0) && $0.scriptURL != nil }
        if !custom.isEmpty {
            SectionHeading(title: "Your scripts", detail: "\(custom.count)")
            Card {
                ForEach(custom) { p in
                    if p.id != custom.first?.id { Divider() }
                    script(p)
                }
            }
        }
        let shipped = store.ordered.filter { !custom.map(\.id).contains($0.id) }
        SectionHeading(title: "Built in", detail: "\(shipped.count)")
        Card {
            ForEach(shipped) { p in
                if p.id != shipped.first?.id { Divider() }
                CardRow(p.name, provider: p) {
                    Text(p.cli).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            let missing = store.catalog.missing.count
            if missing > 0 {
                if !shipped.isEmpty { Divider() }
                CardRow("\(missing) removed", subtitle: "Put their shipped scripts back") {
                    Button("Restore") { store.restoreBuiltins() }.controlSize(.small)
                }
            }
        }
        make
    }

    /// Ways into the faro-provider skill that sits in the providers folder.
    @ViewBuilder private var make: some View {
        let folder = store.scripts
        let prompt = ProviderKit.prompt(for: tool)
        SectionHeading(title: "Make your own")
        Card {
            CardRow("Tool") {
                TextField("CLI name, optional", text: $tool).textFieldStyle(.roundedBorder).frame(width: 150)
            }
            ForEach(ProviderKit.agents) { agent in
                if let executable = store.client.executable(named: agent.cli) {
                    Divider()
                    CardRow(agent.name, subtitle: "Starts in Terminal with the skill") {
                        Button("Start") { ProviderKit.start(agent, executable: executable, prompt: prompt, in: folder) }
                    }
                }
            }
            Divider()
            CardRow("Prompt", subtitle: "For any other agent") {
                copyButton(prompt, key: "prompt")
            }
            Divider()
            CardRow("Folder", subtitle: folder.path.replacingOccurrences(of: NSHomeDirectory(), with: "~")) {
                // Buttons keep their size: the long path gives way, and truncates.
                Button { ProviderKit.openInTerminal(folder) } label: {
                    // As text, the symbol gets the same line height as Copy, so the buttons match.
                    Text(Image(systemName: "apple.terminal")).frame(width: Self.smallButton)
                }
                .help("Open in Terminal").accessibilityLabel("Open in Terminal").fixedSize()
                copyButton(folder.path, key: "path")
            }
        }.controlSize(.small)
        Caption("The folder holds the \(ProviderKit.skillName) skill: it teaches Claude Code, Codex and other agents the Lua contract, and how to test a script with Faro check.")
    }

    /// The label width of the small buttons beside a path or prompt: room for "Copied", so the
    /// Terminal and Copy buttons match and nothing shifts when Copy changes.
    private static let smallButton: CGFloat = 42

    private func copyButton(_ text: String, key: String) -> some View {
        Button {
            ProviderKit.copy(text)
            copied = key
            Task { try? await Task.sleep(for: .seconds(1.5)); if copied == key { copied = nil } }
        } label: {
            Text(copied == key ? "Copied" : "Copy").frame(width: Self.smallButton)
        }.fixedSize()
    }

    @ViewBuilder private func script(_ p: Provider) -> some View {
        CardRow(p.name, subtitle: p.scriptURL?.lastPathComponent, provider: p) {
            if store.trusted(p) {
                Button("Disable") { store.toggleTrust(p) }.disabled(store.readings[p.id]?.busy == true)
            } else {
                Button("Review") { review = review == p.id ? nil : p.id }
            }
        }.controlSize(.small)
        if review == p.id {
            Text("This script can run \(p.cli) with its own arguments. Review the file before enabling it.")
                .font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("Show file") { if let url = p.scriptURL { NSWorkspace.shared.activateFileViewerSelecting([url]) } }
                Spacer()
                Button("Trust and enable") { store.toggleTrust(p); review = nil }
            }.controlSize(.small).padding(.vertical, 10)
        }
    }
}
