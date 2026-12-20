import SwiftUI
import UsageCore

struct ProviderDetails: View {
    let store: UsageStore
    let provider: Provider
    let confirming: Bool
    private var reading: Reading { store.readings[provider.id] ?? Reading() }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            VStack(alignment: .leading, spacing: 0) {
                if confirming {
                    VStack(alignment: .leading, spacing: 6) { confirmation }
                } else {
                    details(now: context.date)
                }
            }
        }
    }

    /// Cards and notices stacked 6 apart, then the options heading and card with
    /// the same spacing as on the settings pages.
    @ViewBuilder private func details(now: Date) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if let usage = reading.usage {
                if let urgent = usage.mostUrgent(at: now) { forecast(Meter(urgent, preferences: store.preferences, now: now), now: now) }
                ForEach(usage.limits) { limit in window(Meter(limit, preferences: store.preferences, now: now), now: now) }
            } else if reading.busy {
                Notice(symbol: "hourglass", title: "Reading \(provider.cli)…", message: "This takes a few seconds.")
            }
            if let message = reading.resetMessage { Notice(symbol: "arrow.counterclockwise", title: message) }
            if let issue = reading.issue { problem(issue) }
        }

        SectionHeading(title: "Options")
        Card {
            if let n = reading.usage?.resets {
                CardRow("Resets") {
                    Text(n == 1 ? "1 available" : "\(n) available").font(.system(size: 12)).foregroundStyle(.secondary)
                    if n > 0 && provider.canReset {
                        Button("Use a reset…") { store.push(.confirm(provider.id)) }
                            .controlSize(.small).disabled(reading.busy)
                    }
                }
                Divider()
            }
            Button { store.push(.provider(provider.id)) } label: {
                CardRow("Menu bar, overview and alerts") { Chevron() }.contentShape(.rect)
            }.buttonStyle(.plain)
        }
    }

    @ViewBuilder private func forecast(_ meter: Meter, now: Date) -> some View {
        if meter.overPace, let end = meter.pace.runsOut, let refill = meter.pace.refills {
            if end <= now {
                Notice(symbol: "clock", title: "Limit reached.",
                       message: "\(meter.noun.prefix(1).uppercased() + meter.noun.dropFirst()) refills \(When.text(refill, now: now)).")
            } else {
                Notice(symbol: "clock", title: "Runs out \(When.text(end, now: now)).",
                       message: "That’s \(When.duration(refill.timeIntervalSince(end))) before \(meter.noun) refills.")
            }
        }
    }

    /// One window per line: the label and pace state, what is left, the bar,
    /// then even pace, run-out and refill times side by side.
    private func window(_ meter: Meter, now: Date) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            // The figure and the window's name share one line; the line under the
            // bar already says how the pace is going.
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text("\(meter.percent)%").font(.system(size: 20, weight: .semibold)).monospacedDigit()
                    .contentTransition(.numericText())
                Text(meter.unit).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                Spacer(minLength: 8)
                Text(meter.limit.label).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
            }
            PaceBar(fill: meter.fill, tick: meter.tick, tint: meter.tint, height: 4).padding(.vertical, 2)
                .help(meter.even.map { "Even pace: \($0)" } ?? "")
            // One plain line: will it last, and when does it refill. The tick on the
            // bar marks even pace; hovering the bar gives the figure.
            HStack {
                Text(outlook(meter, now: now))
                Spacer(minLength: 8)
                Text(refill(meter, now: now))
                    .help(meter.pace.refills.map(When.full) ?? meter.limit.reset ?? "")
            }
            .font(.system(size: 12)).foregroundStyle(.secondary).monospacedDigit().lineLimit(1)
        }
        .padding(Theme.pad)
        .background(Theme.fill, in: .rect(cornerRadius: 10))
        .contextMenu { ShowMenu(store: store, provider: provider, slot: meter.limit.id) }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(meter.limit.label), \(meter.value), \(meter.pace.state.title)")
    }

    private func outlook(_ meter: Meter, now: Date) -> String {
        if let end = meter.pace.runsOut, meter.overPace {
            return end <= now ? "Limit reached" : "Runs out \(When.text(end, now: now))"
        }
        switch meter.pace.state {
        case .unknown: return "No refill time"
        case .even: return "On pace"
        default: return "Lasts until it refills"
        }
    }

    private func refill(_ meter: Meter, now: Date) -> String {
        let text = meter.refills(now: now)
        return text == "—" ? "" : "Refills \(text)"
    }

    @ViewBuilder private func problem(_ issue: String) -> some View {
        if issue == UsageError.folderPrompt.message {
            Notice(symbol: "exclamationmark.circle", title: issue,
                   message: "Run \(provider.cli) from the folder below to review the prompt, then refresh.")
            Caption(store.client.directory.path, top: 0).textSelection(.enabled)
        } else if issue.hasSuffix("not found") {
            Notice(symbol: "exclamationmark.circle", title: "\(provider.cli) isn’t installed.",
                   message: "Install it, sign in using the CLI, then refresh.")
        } else {
            Notice(symbol: "exclamationmark.circle", title: issue)
        }
    }

    @ViewBuilder private var confirmation: some View {
        Notice(symbol: "arrow.counterclockwise", title: "Use one reset?",
               message: "This spends one of your \(provider.name) resets and can’t be undone."
                   + (provider.id == "codex" ? " Codex chooses which window to reset." : ""))
        HStack {
            Button("Cancel") { store.back() }.keyboardShortcut(.cancelAction)
            Spacer()
            Button("Use one reset", role: .destructive) {
                store.back()
                store.refresh(provider, reset: true)
            }
            .disabled(reading.busy || (reading.usage?.resets ?? 0) < 1)
        }
        .controlSize(.regular).padding(.horizontal, Theme.pad).padding(.top, 4)
    }
}

/// Right-click choices for one bar: where it appears.
struct ShowMenu: View {
    let store: UsageStore
    let provider: Provider
    let slot: String
    var body: some View {
        Toggle("Show in Menu Bar", isOn: store.showing(provider.id, slot, in: .menuBar))
        Toggle("Show in Overview", isOn: store.showing(provider.id, slot, in: .overview))
    }
}
