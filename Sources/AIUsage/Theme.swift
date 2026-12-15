import SwiftUI
import UsageCore

/// One set of measurements and neutral tokens for every page. Colour appears
/// only in usage bars; everything else uses the system's label and fill shades.
enum Theme {
    static let width: CGFloat = 374
    static let inset: CGFloat = 10
    static let header: CGFloat = 40
    static let footer: CGFloat = 35
    /// Every text edge in rows, headings and groups sits this far in from the panel inset.
    static let pad: CGFloat = 10
    /// Space between the parts of a row or heading, and between trailing columns.
    static let gap: CGFloat = 8
    /// The least height of a card row; a row with a subtitle grows past it.
    static let row: CGFloat = 32
    /// Width of a trailing column (a switch under a column title). Content in it
    /// sits at its trailing edge, so the last column ends where every row ends.
    static let column: CGFloat = 56
    static let maxHeight: CGFloat = 680

    static let fill = Color.primary.opacity(0.045)
    static let chip = Color.primary.opacity(0.075)
    static let track = Color.primary.opacity(0.1)
    static let neutralBar = Color(nsColor: .systemGray)
}

extension Pace.State {
    var tint: Color {
        switch self {
        case .under: Color(nsColor: .systemGreen)
        case .over: Color(nsColor: .systemOrange)
        case .critical: Color(nsColor: .systemRed)
        case .unknown: Theme.neutralBar
        }
    }

    var title: String {
        switch self {
        case .under: "Under pace"
        case .over: "Over pace"
        case .critical: "Runs out soon"
        case .unknown: "No pace"
        }
    }
}

/// What one limit shows: the displayed percentage, the bar and its even-pace tick.
struct Meter {
    let limit: Limit
    let pace: Pace
    let remaining: Bool
    let colors: Bool

    init(_ limit: Limit, preferences: Preferences, now: Date) {
        self.limit = limit
        pace = limit.pace(at: now)
        remaining = preferences.remaining
        colors = preferences.paceColors
    }

    var percent: Int { limit.percent(remaining: remaining) }
    var unit: String { remaining ? "left" : "used" }
    var value: String { "\(percent)% \(unit)" }
    var fill: Double { Double(percent) / 100 }
    /// Where the bar would end at an even pace.
    var tick: Double? { pace.elapsed.map { remaining ? 1 - $0 : $0 } }
    var even: String? { tick.map { "\(Int(($0 * 100).rounded()))% \(unit)" } }
    var tint: Color { colors ? pace.state.tint : Theme.neutralBar }
    var overPace: Bool { pace.state >= .over && pace.runsOut != nil }


    func refills(now: Date) -> String {
        if let date = pace.refills { return When.text(date, now: now) }
        if let text = limit.reset { return text.components(separatedBy: " (").first ?? text }
        return "—"
    }

    /// "the 5-hour limit", "the weekly limit", "the Gemini · Weekly limit".
    var noun: String {
        switch limit.id {
        case "5h": "the 5-hour limit"
        case "weekly", "monthly", "session": "the \(limit.label.lowercased()) limit"
        default: "the \(limit.label) limit"
        }
    }
}

/// One time format everywhere: a countdown under a day, then weekday and time, then a date.
enum When {
    static func text(_ date: Date, now: Date) -> String {
        let seconds = date.timeIntervalSince(now)
        if seconds < 60 { return "now" }
        if seconds < 86400 { return "in " + duration(seconds) }
        if seconds < 6 * 86400 {
            // "Fri 9 AM" with a 12-hour clock; "Fri 09:00" with a 24-hour clock,
            // where an hour on its own would read as a day.
            let onTheHour = Calendar.current.component(.minute, from: date) == 0
            return weekdayTime(twelveHour && onTheHour ? "EEE j" : "EEE jmm").string(from: date)
        }
        return date.formatted(.dateTime.month(.abbreviated).day())
    }

    private static let twelveHour =
        DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current)?.contains("a") == true

    private static func weekdayTime(_ template: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter
    }

    static func duration(_ seconds: TimeInterval) -> String {
        let minutes = max(1, Int(seconds / 60))
        if minutes < 60 { return "\(minutes)m" }
        let (hours, m) = (minutes / 60, minutes % 60)
        if hours < 24 { return m == 0 ? "\(hours)h" : "\(hours)h \(m)m" }
        let (days, h) = (hours / 24, hours % 24)
        return h == 0 ? "\(days)d" : "\(days)d \(h)h"
    }

    static func full(_ date: Date) -> String { date.formatted(date: .abbreviated, time: .shortened) }
}

struct PaceBar: View {
    let fill: Double
    var tick: Double?
    var tint: Color
    var height: CGFloat = 3
    var dashed = false

    // The track sets the bar's size. The fill and tick are overlays, so the taller
    // tick never changes the layout or the bar's distance to the text around it.
    var body: some View {
        Group {
            if dashed {
                GeometryReader { geo in
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: geo.size.height / 2))
                        path.addLine(to: CGPoint(x: geo.size.width, y: geo.size.height / 2))
                    }
                    .stroke(Theme.track, style: StrokeStyle(lineWidth: height, dash: [4, 3]))
                }
            } else {
                Capsule().fill(Theme.track)
                    .overlay(alignment: .leading) {
                        GeometryReader { geo in
                            Capsule().fill(tint).frame(width: geo.size.width * min(max(fill, 0), 1))
                        }
                    }
                    .overlay {
                        if let tick {
                            GeometryReader { geo in
                                RoundedRectangle(cornerRadius: 1).fill(.primary.opacity(0.45))
                                    .frame(width: 2, height: height + 5)
                                    .position(x: geo.size.width * min(max(tick, 0), 1), y: geo.size.height / 2)
                            }
                        }
                    }
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

struct ProviderTile: View {
    let provider: Provider
    var size: CGFloat = 24
    var body: some View {
        Image(nsImage: Brand.image(provider.icon))
            .resizable().renderingMode(.template).scaledToFit()
            .foregroundStyle(.primary.opacity(0.8))
            .frame(width: size * 0.57, height: size * 0.57)
            .frame(width: size, height: size)
            .background(Theme.chip, in: .rect(cornerRadius: size / 4))
            .accessibilityHidden(true)
    }
}

struct Chip: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary)
            .padding(.horizontal, 5).padding(.vertical, 1)
            .background(Theme.chip, in: .rect(cornerRadius: 4))
    }
}

/// The small title above a card. Trailing content (a detail, column titles) ends
/// at the same edge as the rows below it.
struct SectionHeading<Trailing: View>: View {
    let title: String
    var first = false
    @ViewBuilder var trailing: Trailing
    init(title: String, first: Bool = false, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.first = first
        self.trailing = trailing()
    }
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.gap) {
            Text(title).fontWeight(.medium)
            Spacer(minLength: 0)
            trailing
        }
        .font(.system(size: 11)).foregroundStyle(.secondary)
        .padding(.horizontal, Theme.pad).padding(.top, first ? 0 : 10).padding(.bottom, 3)
        .accessibilityAddTraits(.isHeader)
    }
}

extension SectionHeading where Trailing == Text {
    init(title: String, detail: String = "", first: Bool = false) {
        self.init(title: title, first: first) { Text(detail) }
    }
}

/// A note under a card or a control: small, secondary, at the row text edge.
struct Caption: View {
    let text: String
    var top: CGFloat = 6
    init(_ text: String, top: CGFloat = 6) { self.text = text; self.top = top }
    var body: some View {
        Text(text).font(.system(size: 11)).foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Theme.pad).padding(.top, top)
    }
}

/// A rounded group of rows, as in System Settings.
struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(spacing: 0) { content }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, Theme.pad)
            .background(Theme.fill, in: .rect(cornerRadius: 10))
    }
}

/// The one row layout for every card: optional icon, title and subtitle, then
/// trailing content ending at the card's edge. Same height, font and spacing everywhere.
struct CardRow<Trailing: View>: View {
    let title: String
    var subtitle: String?
    var provider: Provider?
    @ViewBuilder var trailing: Trailing
    init(_ title: String, subtitle: String? = nil, provider: Provider? = nil,
         @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.subtitle = subtitle
        self.provider = provider
        self.trailing = trailing()
    }
    var body: some View {
        HStack(spacing: Theme.gap) {
            if let provider { ProviderTile(provider: provider, size: 20) }
            VStack(alignment: .leading, spacing: 1) {
                Text(title).lineLimit(1)
                if let subtitle {
                    Text(subtitle).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            .layoutPriority(1)
            Spacer(minLength: Theme.gap)
            trailing
        }
        .font(.system(size: 13)).padding(.vertical, 5).frame(minHeight: Theme.row)
    }
}

/// A switch in a trailing column, under a column title in the heading.
struct ColumnSwitch: View {
    let label: String
    @Binding var isOn: Bool
    init(_ label: String, isOn: Binding<Bool>) { self.label = label; _isOn = isOn }
    var body: some View {
        Toggle(label, isOn: $isOn).labelsHidden().toggleStyle(AccentSwitch())
            .frame(width: Theme.column, alignment: .trailing)
    }
}

/// A column title for a heading, over a `ColumnSwitch`.
struct ColumnTitle: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text).lineLimit(1).frame(width: Theme.column, alignment: .trailing) }
}

struct SwitchRow: View {
    let title: String
    @Binding var isOn: Bool
    var body: some View {
        CardRow(title) {
            Toggle(title, isOn: $isOn).labelsHidden().toggleStyle(AccentSwitch())
        }
    }
}

/// A grey panel with a symbol and one sentence, for forecasts, problems and results.
struct Notice: View {
    let symbol: String
    let title: String
    var message = ""
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: symbol).foregroundStyle(.secondary).frame(width: 14)
            Text("\(Text(title).fontWeight(.semibold))\(Text(message.isEmpty ? "" : " " + message).foregroundStyle(.secondary))")
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 12)).lineSpacing(1)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.pad)
        .background(Theme.fill, in: .rect(cornerRadius: 10))
    }
}

struct IconButton: View {
    let label: String
    let symbol: String
    var busy: Bool
    var action: () -> Void
    init(_ label: String, _ symbol: String, busy: Bool = false, action: @escaping () -> Void) {
        self.label = label; self.symbol = symbol; self.busy = busy; self.action = action
    }
    var body: some View {
        Button(action: action) {
            ZStack {
                if busy { ProgressView().controlSize(.small) }
                else { Image(systemName: symbol).font(.system(size: 13, weight: .medium)) }
            }.frame(width: 26, height: 26).contentShape(.rect)
        }
        .buttonStyle(HoverStyle(radius: 8)).disabled(busy).help(label).accessibilityLabel(label)
    }
}

struct HoverStyle: ButtonStyle {
    var radius: CGFloat = 12
    @State private var hovered = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(.rect(cornerRadius: radius))
            .background(.primary.opacity(configuration.isPressed ? 0.1 : (hovered ? 0.055 : 0)),
                        in: .rect(cornerRadius: radius))
            .onHover { hovered = $0 }
    }
}

struct Chevron: View {
    var body: some View {
        Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold))
            .foregroundStyle(.tertiary).accessibilityHidden(true)
    }
}

/// A switch drawn in the accent colour. The menu panel never activates the app,
/// and system switches turn grey in an inactive app; this one keeps its colour
/// so it matches the segmented controls next to it.
struct AccentSwitch: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        let on = configuration.isOn
        Button { withAnimation(.smooth(duration: 0.15)) { configuration.isOn.toggle() } } label: {
            Capsule()
                .fill(on ? Color.accentColor : Color.primary.opacity(0.18))
                .frame(width: 32, height: 18)
                .overlay(alignment: on ? .trailing : .leading) {
                    Circle().fill(.white).shadow(color: .black.opacity(0.25), radius: 1, y: 0.5)
                        .frame(width: 16, height: 16).padding(1)
                }
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        // VoiceOver and keyboard users get the standard switch.
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}
