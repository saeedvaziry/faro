import SwiftUI
import UniformTypeIdentifiers
import UsageCore

struct SettingsPages: View {
    @Bindable var store: UsageStore
    let page: Page
    @State private var review: String?
    @State private var dragging: String?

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
            CardRow("Refresh") {
                Picker("Refresh", selection: $store.preferences.minutes) {
                    Text("Manually").tag(0)
                    ForEach([5, 15, 30, 60], id: \.self) { Text("Every \($0) min").tag($0) }
                }.labelsHidden().frame(width: 124)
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
                        .frame(width: 108)
                }.controlSize(.small)
            }
        }
        SectionHeading(title: "Menu bar")
        Card {
            SwitchRow(title: "Show icons", isOn: $store.preferences.menuBarIcons)
        }

        if let message = store.shortcutError ?? store.alertError {
            Text(message).font(.system(size: 11)).foregroundStyle(.secondary)
                .padding(.horizontal, Theme.pad).padding(.top, 6)
        }

        SectionHeading(title: "Providers", detail: "Drag to reorder")
        Card {
            ForEach(store.active) { p in
                if p.id != store.active.first?.id { Divider() }
                providerRow(p)
            }
        }
    }

    /// Icon, name, where it shows, chevron, switch: the trailing parts end at one edge in every row.
    private func providerRow(_ p: Provider) -> some View {
        HStack(spacing: 8) {
            Button { store.push(.provider(p.id)) } label: {
                HStack(spacing: 8) {
                    ProviderTile(provider: p, size: 20)
                    Text(p.name).lineLimit(1).layoutPriority(1)
                    Spacer(minLength: 8)
                    Text(summary(p)).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
                    Chevron()
                }
                .frame(minHeight: 32).contentShape(.rect)
            }.buttonStyle(.plain).help("Choose what \(p.name) shows")
            Toggle("Use \(p.name)", isOn: Binding(get: { !store.preferences.disabled.contains(p.id) },
                                                 set: { store.setEnabled($0, p) }))
                .labelsHidden().toggleStyle(AccentSwitch())
        }
        .font(.system(size: 13))
        .background(dragging == p.id ? Theme.fill : .clear)
        .onDrag {
            dragging = p.id
            return NSItemProvider(object: p.id as NSString)
        }
        .onDrop(of: [.text], delegate: Reorder(target: p.id, store: store, dragging: $dragging))
        .accessibilityAction(named: "Move up") { store.move(p, by: -1) }
        .accessibilityAction(named: "Move down") { store.move(p, by: 1) }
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
        HStack {
            Text("Window").fontWeight(.medium)
            Spacer()
            Text("Menu bar").frame(width: 56)
            Text("Overview").frame(width: 56)
        }
        .font(.system(size: 11)).foregroundStyle(.secondary)
        .padding(.horizontal, Theme.pad * 2).padding(.bottom, 3)
        Card {
            ForEach(ids, id: \.self) { id in
                if id != ids.first { Divider() }
                HStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(Slot.title(id, in: usage)).lineLimit(1)
                        if id == Slot.urgent {
                            Text("Follows the tightest window").font(.system(size: 11)).foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 8)
                    Toggle("\(Slot.title(id, in: usage)) in menu bar", isOn: store.showing(p.id, id, in: .menuBar))
                        .labelsHidden().toggleStyle(AccentSwitch()).frame(width: 56)
                    Toggle("\(Slot.title(id, in: usage)) in overview", isOn: store.showing(p.id, id, in: .overview))
                        .labelsHidden().toggleStyle(AccentSwitch()).frame(width: 56)
                }
                .font(.system(size: 13)).frame(minHeight: 36)
            }
        }
        if usage == nil {
            Text("\(p.name)’s other windows appear here after its first reading.")
                .font(.system(size: 11)).foregroundStyle(.secondary).padding(.horizontal, Theme.pad).padding(.top, 6)
        }

        SectionHeading(title: "Alerts")
        Card {
            CardRow("Pace alerts") {
                if !store.preferences.alerts {
                    Text("Off in Settings").font(.system(size: 12)).foregroundStyle(.secondary)
                }
                Toggle("Pace alerts", isOn: Binding(
                    get: { store.preferences.alerts && !store.preferences.mutedAlerts.contains(p.id) },
                    set: { on in
                        if on { store.preferences.mutedAlerts.remove(p.id) }
                        else { store.preferences.mutedAlerts.insert(p.id) }
                    }))
                .labelsHidden().toggleStyle(AccentSwitch()).disabled(!store.preferences.alerts)
            }
        }
    }

    @ViewBuilder private var scripts: some View {
        Text("Add a .lua file to the providers folder, then reload. Enable only scripts you trust: they can run commands as you.")
            .font(.system(size: 12)).foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true).padding(.horizontal, Theme.pad)
        HStack {
            Button("Open folder", systemImage: "folder") { NSWorkspace.shared.open(store.scripts) }
            Spacer()
            Button("Reload", systemImage: "arrow.clockwise") { review = nil; store.reload() }.disabled(store.busy)
        }.controlSize(.small).padding(.horizontal, Theme.pad).padding(.top, 8)
        ForEach(store.catalog.issues, id: \.self) {
            Text($0).font(.system(size: 11)).foregroundStyle(.secondary).padding(.horizontal, Theme.pad).padding(.top, 6)
        }
        let custom = store.ordered.filter { $0.scriptURL != nil }
        if !custom.isEmpty {
            SectionHeading(title: "Your scripts", detail: "\(custom.count)")
            Card {
                ForEach(custom) { p in
                    if p.id != custom.first?.id { Divider() }
                    script(p)
                }
            }
        }
        SectionHeading(title: "Built in", detail: "\(store.ordered.count - custom.count)")
        Card {
            ForEach(store.ordered.filter { $0.scriptURL == nil }) { p in
                if p.id != store.ordered.first(where: { $0.scriptURL == nil })?.id { Divider() }
                HStack(spacing: 8) {
                    ProviderTile(provider: p, size: 20)
                    Text(p.name)
                    Spacer()
                    Text(p.cli).font(.system(size: 12)).foregroundStyle(.secondary)
                }.font(.system(size: 13)).frame(minHeight: 32)
            }
        }
    }

    @ViewBuilder private func script(_ p: Provider) -> some View {
        HStack(spacing: 8) {
            ProviderTile(provider: p, size: 20)
            VStack(alignment: .leading, spacing: 1) {
                Text(p.name)
                Text(p.scriptURL?.lastPathComponent ?? "").font(.system(size: 11)).foregroundStyle(.secondary)
            }
            Spacer()
            if store.trusted(p) {
                Button("Disable") { store.toggleTrust(p) }.disabled(store.readings[p.id]?.busy == true)
            } else {
                Button("Review") { review = review == p.id ? nil : p.id }
            }
        }.font(.system(size: 13)).controlSize(.small).frame(minHeight: 40)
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

/// Moves a provider while it is dragged over another row.
private struct Reorder: DropDelegate {
    let target: String
    let store: UsageStore
    @Binding var dragging: String?

    func dropEntered(info: DropInfo) {
        guard let dragging, dragging != target else { return }
        withAnimation(.smooth(duration: 0.2)) { store.move(dragging, to: target) }
    }
    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }
    func performDrop(info: DropInfo) -> Bool {
        dragging = nil
        return true
    }
}
