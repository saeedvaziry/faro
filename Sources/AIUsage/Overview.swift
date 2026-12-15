import SwiftUI
import UsageCore

struct Overview: View {
    let store: UsageStore
    var body: some View {
        let list = store.visible
        VStack(spacing: 0) {
            if list.isEmpty {
                Text("No providers shown").font(.headline).padding(.top, 16)
                Text("Choose providers in Menu layout.").foregroundStyle(.secondary).padding(.bottom, 24)
            }
            ForEach(list) { provider in
                if provider.id != list.first?.id { Divider().padding(.horizontal, 9) }
                Button { store.push(.detail(provider.id)) } label: {
                    row(provider).padding(.horizontal, 9).padding(.vertical, 8)
                }.buttonStyle(HoverStyle())
            }
            Divider().padding(.horizontal, 9)
            HStack {
                if store.busy { Text("Checking limits…") }
                else if let date = store.lastChecked {
                    TimelineView(.periodic(from: date, by: 60)) { context in
                        let minutes = Int(context.date.timeIntervalSince(date) / 60)
                        Text(minutes < 1 ? "Checked just now" : "Checked \(minutes) min ago")
                    }
                }
                Spacer()
                Button { store.push(.layout) } label: {
                    Label("Customize", systemImage: "slider.horizontal.3").padding(.horizontal, 8).padding(.vertical, 6)
                }.buttonStyle(HoverStyle())
            }.font(.system(size: 12)).foregroundStyle(.secondary).padding(.leading, 9).padding(.top, 6)
        }
    }

    private func row(_ provider: Provider) -> some View {
        let state = store.readings[provider.id] ?? Reading()
        let limits = store.limits(provider)
        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
                ProviderIcon(provider: provider)
                Text(provider.name).font(.system(size: 14, weight: .semibold)).lineLimit(1)
                Spacer(minLength: 4)
                if state.busy { ProgressView().controlSize(.mini) }
                else if let issue = state.issue {
                    Text(issue.hasSuffix("not found") ? "Not installed" : "Check CLI")
                        .foregroundStyle(.secondary).help(issue)
                } else if limits.isEmpty {
                    Text("Limits hidden").foregroundStyle(.secondary)
                } else if let n = state.usage?.resets, n > 0, store.preferences.showResetCounts {
                    Label(n == 1 ? "1 reset" : "\(n) resets", systemImage: "arrow.counterclockwise")
                        .font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                }
                Chevron()
            }.font(.system(size: 12))
            if !limits.isEmpty {
                LimitGrid(limits: limits, icon: provider.icon, preferences: store.preferences)
            }
        }
    }
}

struct LimitGrid: View {
    let limits: [Limit]
    let icon: String
    let preferences: Preferences
    var detailed = false

    var body: some View {
        VStack(spacing: 12) {
            ForEach(Array(stride(from: 0, to: limits.count, by: 2)), id: \.self) { i in
                HStack(alignment: .top, spacing: 19) {
                    meter(limits[i])
                    if i + 1 < limits.count { meter(limits[i + 1]) }
                }
            }
        }
    }

    private func meter(_ limit: Limit) -> some View {
        let percent = limit.percent(remaining: preferences.remaining)
        let tint = Brand.color(icon)
        return VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(limit.label).font(.system(size: 12)).foregroundStyle(.secondary)
                    .lineLimit(1).minimumScaleFactor(0.82).help(limit.label)
                Spacer(minLength: 2)
                Text(preferences.remaining ? "\(percent)% left" : "\(percent)%").font(.system(size: 13, weight: .semibold, design: .rounded))
                    .monospacedDigit().contentTransition(.numericText()).fixedSize()
            }
            Capsule().fill(.primary.opacity(0.10)).frame(height: 5)
                .overlay(alignment: .leading) {
                    GeometryReader { geo in
                        Capsule().fill(tint.gradient)
                            .frame(width: geo.size.width * CGFloat(percent) / 100)
                    }
                }
            if preferences.showResetTimes || detailed {
                if let date = limit.resetDate {
                    Text("Resets \(date.formatted(.dateTime.weekday().hour().minute()))")
                        .help(date.formatted()).font(.system(size: 11)).foregroundStyle(.secondary)
                } else if let text = limit.reset {
                    let compact = text.components(separatedBy: " (").first ?? text
                    Text("Resets \(detailed ? text : compact)")
                        .lineLimit(detailed ? 3 : 1).help(text).font(.system(size: 11)).foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityValue("\(percent) percent \(preferences.remaining ? "remaining" : "used")")
    }
}
