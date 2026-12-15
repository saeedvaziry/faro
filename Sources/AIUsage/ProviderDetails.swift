import SwiftUI
import UsageCore

struct ProviderDetails: View {
    let store: UsageStore
    let provider: Provider
    let confirming: Bool
    private var reading: Reading { store.readings[provider.id] ?? Reading() }

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            if confirming {
                confirmation
            } else {
                if let usage = reading.usage {
                    LimitGrid(limits: usage.limits, icon: provider.icon, preferences: store.preferences, detailed: true)
                    if let n = usage.resets {
                        SettingsGroup {
                            HStack {
                                Text(n == 1 ? "1 reset available" : "\(n) resets available")
                                Spacer()
                                if n > 0 && provider.canReset {
                                    Button("Use reset…") { store.push(.confirm(provider.id)) }.disabled(reading.busy)
                                }
                            }.frame(height: 40)
                            if let detail = usage.resetDetail { Text(detail).font(.caption).padding(.bottom, 8) }
                        }
                    }
                }
                if let message = reading.resetMessage { Text(message).font(.callout) }
                if let issue = reading.issue { setup(issue) }
                SettingsGroup {
                    HStack {
                        Text("Menu bar")
                        Spacer()
                        BarPicker(store: store, provider: provider)
                    }.frame(height: 40)
                    ForEach(reading.usage?.limits ?? []) { limit in
                        Divider()
                        SettingSwitch(title: "Show \(limit.label)", isOn: Binding(get: {
                            !store.hiddenLimits(provider).contains(limit.id)
                        }, set: { show in
                            var hidden = store.hiddenLimits(provider)
                            if show { hidden.remove(limit.id) } else { hidden.insert(limit.id) }
                            store.preferences.hiddenLimits[provider.id] = hidden
                        }))
                    }
                }.controlSize(.small)
                HStack {
                    Text(provider.command).lineLimit(2)
                    Spacer()
                    if let date = reading.date { Text(date, style: .time) }
                }.font(.system(size: 12)).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 8).padding(.bottom, 7).fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private func setup(_ issue: String) -> some View {
        Text(issue).font(.headline)
        if issue == UsageError.folderPrompt.message {
            Text("Run \(provider.cli) from this folder to review the prompt, then refresh.").foregroundStyle(.secondary)
            Text(store.client.directory.path).font(.callout).textSelection(.enabled)
        } else if issue.hasSuffix("not found") {
            Text("Install \(provider.cli) and sign in using the CLI, then refresh.").foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private var confirmation: some View {
        Text("Use one reset?").font(.title3.bold())
        Text("This spends one of your available \(provider.name) resets. It can’t be undone.")
        if provider.id == "codex" { Text("Codex chooses the next available reset.").foregroundStyle(.secondary) }
        HStack {
            Button("Cancel") { store.back() }
            Spacer()
            Button("Use one reset", role: .destructive) {
                store.back()
                store.refresh(provider, reset: true)
            }.buttonStyle(.borderedProminent).tint(.red).disabled(reading.busy || (reading.usage?.resets ?? 0) < 1)
        }
    }
}
