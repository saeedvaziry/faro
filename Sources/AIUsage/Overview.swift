import SwiftUI
import UsageCore

struct Overview: View {
    let store: UsageStore
    @State private var drag = RowDrag()

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            // One flat list in the user's order. A CLI that isn't installed is
            // known before any check runs, so rows never appear or vanish later.
            let shown = store.visible.filter { store.readings[$0.id]?.issue?.hasSuffix("not found") != true }
            VStack(alignment: .leading, spacing: 0) {
                if shown.isEmpty {
                    VStack(spacing: 4) {
                        Text("No tools shown").font(.system(size: 13, weight: .semibold))
                        Text("Turn tools on in Settings.").font(.system(size: 12)).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity).padding(.vertical, 20)
                }
                ForEach(shown) { provider in
                    Button { if !drag.suppressesClick { store.push(.detail(provider.id)) } } label: { row(provider, now: context.date, last: provider.id == shown.last?.id) }
                        .buttonStyle(HoverStyle(radius: 10))
                        .reorderable(provider, in: shown.map(\.id), drag: drag, store: store, radius: 10)
                }
            }
            .coordinateSpace(name: RowDrag.space)
        }
    }

    /// Every state (loading, loaded, failed) has the same lines, so a row keeps its
    /// height and the menu keeps its size while checks finish. A provider showing
    /// several windows gets one bar per window.
    private func row(_ provider: Provider, now: Date, last: Bool) -> some View {
        let reading = store.readings[provider.id] ?? Reading()
        let slots = Slot.limits(store.preferences.overviewSlots(provider.id), in: reading.usage, now: now)
            .map { (id: $0.id, meter: $0.limit.map { Meter($0, preferences: store.preferences, now: now) }) }
        let problem = reading.usage == nil ? reading.issue.map { Problem($0, cli: provider.cli) } : nil
        let single = slots.count <= 1 || problem != nil
        let resets = reading.usage?.resets ?? 0

        // The icon sits in the name's line, so the bars below take the row's full width.
        return VStack(alignment: .leading, spacing: single ? 4 : 6) {
            HStack(spacing: 6) {
                ProviderTile(provider: provider, size: 18)
                Text(provider.name).font(.system(size: 13, weight: .medium)).lineLimit(1)
                if resets > 0 && provider.canReset { Chip(resets == 1 ? "1 reset" : "\(resets) resets") }
                if reading.busy && reading.usage != nil { ProgressView().controlSize(.mini).help("Checking…") }
                Spacer(minLength: 4)
                if single { value(slots.first?.meter, problem: problem).font(.system(size: 13, weight: .semibold)) }
            }
            .frame(height: 18)
            if let problem {
                PaceBar(fill: 0, tint: .clear, dashed: true)
                line(problem.status, problem.fix)
            } else if single, let slot = slots.first {
                bar(slot.meter)
                line(status(slot.meter, now: now), refill(slot.meter, now: now))
            } else {
                ForEach(slots, id: \.id) { slot in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(slot.meter?.limit.label ?? Slot.title(slot.id, in: reading.usage))
                                .font(.system(size: 11)).foregroundStyle(.secondary)
                            Spacer()
                            value(slot.meter, problem: nil).font(.system(size: 12, weight: .semibold))
                        }
                        .lineLimit(1).frame(height: 14)
                        bar(slot.meter)
                        line(pace(slot.meter, now: now), refill(slot.meter, now: now))
                    }
                }
            }
        }
        // The last row ends close to the footer, like the cards on other pages.
        .padding(.horizontal, Theme.pad).padding(.top, 7).padding(.bottom, last ? 2 : 7)
        .contentShape(.rect)
        .help(problem?.message ?? "")
        .contextMenu {
            // One bar: its choices directly. Several: one titled section per bar.
            if slots.count == 1, let slot = slots.first {
                ShowMenu(store: store, provider: provider, slot: slot.id)
            } else {
                ForEach(slots, id: \.id) { slot in
                    Section(slot.meter?.limit.label ?? Slot.title(slot.id, in: reading.usage)) {
                        ShowMenu(store: store, provider: provider, slot: slot.id)
                    }
                }
            }
            Divider()
            Button("\(provider.name) Settings…") { store.push(.provider(provider.id)) }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func value(_ meter: Meter?, problem: Problem?) -> some View {
        if let meter {
            Text(meter.value).monospacedDigit().contentTransition(.numericText())
        } else if let problem {
            Text(problem.title)
        } else {
            Text("00% left").redacted(reason: .placeholder)
        }
    }

    @ViewBuilder private func bar(_ meter: Meter?) -> some View {
        if let meter {
            PaceBar(fill: meter.fill, tick: meter.tick, tint: meter.tint)
                .help(meter.pace.refills.map { "Refills \(When.full($0))" } ?? "")
        } else {
            PaceBar(fill: 0, tint: .clear)
        }
    }

    private func line(_ left: String, _ right: String) -> some View {
        HStack {
            Text(left)
            Spacer(minLength: 8)
            Text(right)
        }
        .font(.system(size: 11)).foregroundStyle(.secondary).monospacedDigit().lineLimit(1)
        .frame(height: 13)
    }

    /// With one bar: the window's name and how it is going.
    private func status(_ meter: Meter?, now: Date) -> String {
        guard let meter else { return "Checking…" }
        if meter.overPace { return pace(meter, now: now) }
        switch meter.pace.state {
        case .under: return "\(meter.limit.label), under pace"
        case .even: return "\(meter.limit.label), on pace"
        default: return meter.limit.label
        }
    }

    /// With several bars, each already named: how it is going.
    private func pace(_ meter: Meter?, now: Date) -> String {
        guard let meter else { return "Checking…" }
        if meter.overPace, let end = meter.pace.runsOut {
            return end <= now ? "Limit reached" : "Runs out \(When.text(end, now: now))"
        }
        return meter.pace.state.title
    }

    private func refill(_ meter: Meter?, now: Date) -> String {
        guard let meter else { return "" }
        let refill = meter.refills(now: now)
        return refill == "—" ? "" : (meter.pace.refills == nil ? "Resets \(refill)" : "Refills \(refill)")
    }
}

/// A short description of a failed reading, for one overview row.
struct Problem {
    let title, status, fix, message: String

    init(_ message: String, cli: String) {
        self.message = message
        switch message {
        case _ where message.hasSuffix("not found"):
            (title, status, fix) = ("Not installed", "\(cli) isn’t on this Mac", "Install \(cli)")
        case _ where message.hasPrefix("Sign in"):
            (title, status, fix) = ("Sign in", "Not signed in", "Open \(cli) to fix")
        case UsageError.folderPrompt.message:
            (title, status, fix) = ("Review", "Folder prompt waiting", "Open \(cli) to fix")
        case _ where message.contains("rate limiting"):
            (title, status, fix) = ("Paused", "Rate limited by the CLI", "Try again later")
        case _ where message.contains("Update it"):
            (title, status, fix) = ("Update", "CLI version not supported", "Update \(cli)")
        default:
            (title, status, fix) = ("Check CLI", "Couldn’t read usage", "Select for details")
        }
    }
}
