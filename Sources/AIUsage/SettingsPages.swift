import SwiftUI
import UsageCore

struct SettingsPages: View {
    @Bindable var store: UsageStore
    let page: Page
    @State private var review: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            switch page {
            case .settings: settings
            case .bar: bar
            case .layout: layout
            case .scripts: scripts
            default: EmptyView()
            }
        }
        .padding(.horizontal, 4).padding(.bottom, 4)
        .toggleStyle(.switch).controlSize(.small)
    }

    @ViewBuilder private var settings: some View {
        SettingsGroup {
            link("Menu bar", symbol: "menubar.rectangle", value: "\(store.pinned.count) pinned", page: .bar)
            Divider()
            link("Menu layout", symbol: "slider.horizontal.3", value: "\(store.visible.count) shown", page: .layout)
            Divider()
            link("Lua providers", symbol: "chevron.left.forwardslash.chevron.right", page: .scripts)
        }
        SettingsGroup {
            HStack {
                Text("Percentages")
                Spacer()
                Picker("Percentages", selection: $store.preferences.remaining) {
                    Text("Used").tag(false)
                    Text("Remaining").tag(true)
                }.labelsHidden().pickerStyle(.segmented).frame(width: 164)
            }.frame(height: 40)
            Divider()
            HStack {
                Text("Refresh")
                Spacer()
                Picker("Refresh", selection: $store.preferences.minutes) {
                    Text("Manually").tag(0)
                    ForEach([5, 15, 30, 60], id: \.self) { Text("Every \($0) min").tag($0) }
                }.labelsHidden().fixedSize()
            }.frame(height: 40)
            Divider()
            HStack(spacing: 5) {
                Text("Global shortcut")
                Spacer()
                Button(store.recording ? "Press shortcut…" : store.preferences.shortcut?.label ?? "Record") {
                    if store.recording { store.cancelRecording() } else { store.record() }
                }.buttonStyle(.bordered).font(.system(size: 13, weight: .medium))
                if store.preferences.shortcut != nil || store.recording {
                    Button { store.applyShortcut(nil) } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                        .buttonStyle(.plain).help("Remove shortcut").accessibilityLabel("Remove shortcut")
                }
            }.frame(height: 40)
            if let error = store.shortcutError { Text(error).font(.caption).foregroundStyle(.secondary).padding(.bottom, 8) }
        }
        HStack {
            Text("ai-usage").foregroundStyle(.secondary)
            Spacer()
            Button("Quit ai-usage") { NSApplication.shared.terminate(nil) }.buttonStyle(.bordered)
        }.padding(.horizontal, 7)
    }

    private func link(_ title: String, symbol: String, value: String = "", page: Page) -> some View {
        Button { store.push(page) } label: {
            HStack(spacing: 9) {
                Image(systemName: symbol).frame(width: 20)
                Text(title)
                Spacer()
                Text(value).font(.system(size: 12)).foregroundStyle(.secondary)
                Chevron()
            }.frame(height: 41).padding(.horizontal, 5)
        }.buttonStyle(HoverStyle())
    }

    @ViewBuilder private var bar: some View {
        Text("Pick a limit for each icon. Hide all to show only the app icon.")
            .foregroundStyle(.secondary).padding(.horizontal, 6).fixedSize(horizontal: false, vertical: true)
        SettingsGroup {
            ForEach(store.active) { p in
                if p.id != store.active.first?.id { Divider() }
                HStack(spacing: 8) {
                    ProviderIcon(provider: p, size: 18)
                    Text(p.name).lineLimit(1)
                    Spacer()
                    BarPicker(store: store, provider: p)
                }.frame(height: 43)
            }
        }
        if !store.pinned.isEmpty {
            HStack {
                Text("Preview").foregroundStyle(.secondary)
                Spacer()
                Image(nsImage: Brand.statusImage(for: store).0).resizable().scaledToFit().frame(maxHeight: 20)
            }.padding(.horizontal, 7)
        }
    }

    @ViewBuilder private var layout: some View {
        SettingsGroup {
            HStack {
                Text("Sort by")
                Spacer()
                Picker("Sort by", selection: $store.preferences.sort) {
                    ForEach(SortOrder.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.labelsHidden().fixedSize()
            }.frame(height: 38)
            Divider()
            SettingSwitch(title: "Reset times", isOn: $store.preferences.showResetTimes)
            Divider()
            SettingSwitch(title: "Available resets", isOn: $store.preferences.showResetCounts)
        }
        SettingsGroup {
            ForEach(store.active) { p in
                if p.id != store.active.first?.id { Divider() }
                HStack(spacing: 6) {
                    ProviderIcon(provider: p, size: 18)
                    Button { store.push(.detail(p.id)) } label: {
                        HStack(spacing: 5) { Text(p.name).lineLimit(1); Chevron(); Spacer(minLength: 0) }
                            .frame(height: 31).padding(.horizontal, 4)
                    }.buttonStyle(HoverStyle())
                    ForEach([-1, 1], id: \.self) { offset in
                        Button { store.move(p, by: offset) } label: {
                            Image(systemName: offset < 0 ? "arrow.up" : "arrow.down").frame(width: 22, height: 24)
                        }.buttonStyle(HoverStyle()).accessibilityLabel("Move \(p.name) \(offset < 0 ? "up" : "down")")
                            .disabled(p.id == (offset < 0 ? store.active.first?.id : store.active.last?.id))
                    }
                    Toggle("Show \(p.name)", isOn: Binding(get: { !store.preferences.hidden.contains(p.id) }, set: { on in
                        if on {
                            store.preferences.hidden.remove(p.id)
                            store.refresh(p)
                        } else { store.preferences.hidden.insert(p.id) }
                    })).labelsHidden().padding(.leading, 5)
                }.frame(height: 41)
            }
        }
        Text("Select a provider to choose its limits. Arrows set the custom menu and menu bar order.")
            .font(.system(size: 12)).foregroundStyle(.secondary).padding(.horizontal, 6)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var scripts: some View {
        Text("Add a .lua file to the providers folder, then reload. Enable only scripts you trust: they can run commands as you.")
            .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        HStack {
            Button("Open folder", systemImage: "folder") { NSWorkspace.shared.open(store.scripts) }
            Spacer()
            Button("Reload", systemImage: "arrow.clockwise") { review = nil; store.reload() }.disabled(store.busy)
        }.controlSize(.regular)
        ForEach(store.catalog.issues, id: \.self) { Text($0).font(.caption).foregroundStyle(.secondary) }
        ForEach(store.ordered.filter { $0.scriptURL != nil }) { p in
            SettingsGroup {
                HStack {
                    ProviderIcon(provider: p)
                    VStack(alignment: .leading) {
                        Text(p.name).fontWeight(.medium)
                        Text(p.scriptURL?.lastPathComponent ?? "").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if store.trusted(p) {
                        Button("Disable") { store.toggleTrust(p) }.disabled(store.readings[p.id]?.busy == true)
                    } else {
                        Button("Review") { review = review == p.id ? nil : p.id }
                    }
                }.padding(.vertical, 9)
                if review == p.id {
                    Text("This script can run \(p.cli) with its own arguments. Review the file before enabling it.")
                        .fixedSize(horizontal: false, vertical: true)
                    HStack {
                        Button("Show file") { if let url = p.scriptURL { NSWorkspace.shared.activateFileViewerSelecting([url]) } }
                        Spacer()
                        Button("Trust and enable") { store.toggleTrust(p); review = nil }.buttonStyle(.borderedProminent)
                    }.padding(.vertical, 9)
                }
            }
        }
        Text("Built-in providers").font(.headline).padding(.top, 4)
        ForEach(store.ordered.filter { $0.scriptURL == nil }) { p in
            HStack {
                ProviderIcon(provider: p, size: 17)
                Text(p.name)
                Spacer()
                Text(p.cli).foregroundStyle(.secondary)
            }.padding(.horizontal, 4)
        }
    }
}

struct BarPicker: View {
    let store: UsageStore
    let provider: Provider
    private var choices: [BarDisplay] {
        let limits = store.readings[provider.id]?.usage?.limits ?? []
        var choices: [BarDisplay] = [.hidden, .icon, .automatic]
        if limits.isEmpty || limits.contains(where: { $0.id == "5h" }) { choices.append(.fiveHour) }
        if limits.isEmpty || limits.contains(where: { $0.id == "weekly" }) { choices.append(.weekly) }
        if choices.contains(.fiveHour) && choices.contains(.weekly) { choices.append(.both) }
        for limit in limits where limit.id != "5h" && limit.id != "weekly" {
            choices.append(.window(limit.id, limit.label))
        }
        let selected = store.display(provider)
        if !choices.contains(selected) { choices.append(selected) }
        return choices
    }
    var body: some View {
        Picker("\(provider.name) in menu bar", selection: Binding(get: { store.display(provider) }, set: { choice in
            store.preferences.bar[provider.id] = choice
            if choice != .hidden && store.readings[provider.id]?.usage == nil { store.refresh(provider) }
        })) {
            ForEach(choices, id: \.self) { Text($0.title).tag($0) }
        }.labelsHidden().frame(width: 142)
    }
}

struct SettingSwitch: View {
    let title: String
    @Binding var isOn: Bool
    var body: some View {
        HStack {
            Text(title)
            Spacer()
            Toggle(title, isOn: $isOn).labelsHidden().toggleStyle(.switch)
        }.frame(height: 38)
    }
}

struct SettingsGroup<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(spacing: 0) { content }.frame(maxWidth: .infinity)
            .padding(.horizontal, 12).padding(.vertical, 3)
            .background(.primary.opacity(0.055), in: .rect(cornerRadius: 15))
    }
}
