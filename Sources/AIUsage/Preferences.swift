import Foundation
import UsageCore

/// What can be shown for a provider: one of its windows by ID, or whichever is most urgent.
enum Slot {
    static let urgent = "*"

    static func title(_ id: String, in usage: Usage?) -> String {
        if id == urgent { return "Most urgent" }
        return usage?.limits.first { $0.id == id }?.label ?? id
    }

    /// The limits for a set of slot IDs: most urgent first, then the provider's own order.
    /// A window chosen twice (directly and as the most urgent) appears once.
    static func limits(_ ids: Set<String>, in usage: Usage?, now: Date) -> [(id: String, limit: Limit?)] {
        var result: [(String, Limit?)] = []
        var seen = Set<String>()
        if ids.contains(urgent) {
            let limit = usage?.mostUrgent(at: now)
            result.append((urgent, limit))
            if let limit { seen.insert(limit.id) }
        }
        let known = usage?.limits.map(\.id) ?? []
        for id in known + ids.filter({ $0 != urgent && !known.contains($0) }).sorted() where ids.contains(id) {
            guard !seen.contains(id) else { continue }
            seen.insert(id)
            result.append((id, usage?.limits.first { $0.id == id }))
        }
        return result
    }
}

struct Preferences: Codable {
    var order: [String] = []
    /// Providers turned off: not shown and not polled.
    var disabled: Set<String> = []
    /// Windows shown in the menu bar, by provider. Missing or empty: none.
    var menuBar: [String: Set<String>] = [:]
    /// Whether the menu bar holds the user's choice. Until then, a launch pins the first installed
    /// provider.
    var menuBarChosen = false
    /// What versions before 0.2.0 pinned on every first launch, installed or not.
    private static let oldDefault: [String: Set<String>] = ["claude": [Slot.urgent], "codex": [Slot.urgent]]
    /// Windows shown in the overview, by provider. Missing: the most urgent one. Empty: none.
    var overview: [String: Set<String>] = [:]
    var menuBarIcons = true
    var remaining = true
    var paceColors = true
    var alerts = false
    /// Alert when a limit reaches this percentage used. Nil: off.
    var alertAt: Int?
    var mutedAlerts: Set<String> = []
    var minutes = 15
    var shortcut: Shortcut? = .standard
    var trustedScripts: [String: String] = [:]

    func menuBarSlots(_ id: String) -> Set<String> { menuBar[id] ?? [] }
    func overviewSlots(_ id: String) -> Set<String> { overview[id] ?? [Slot.urgent] }

    init() {}

    private enum CodingKeys: String, CodingKey {
        case order, disabled, menuBar, menuBarChosen, overview, menuBarIcons, remaining, paceColors, alerts, alertAt, mutedAlerts
        case minutes, shortcut, trustedScripts
        // Earlier versions: a single menu bar choice per provider, and providers hidden from the menu.
        case bar, hidden
    }

    private enum LegacyBar: Decodable {
        case hidden, icon, urgent, automatic, fiveHour, weekly, both, window(String, String)
        var slots: Set<String> {
            switch self {
            case .hidden, .icon: []
            case .urgent, .automatic: [Slot.urgent]
            case .fiveHour: ["5h"]
            case .weekly: ["weekly"]
            case .both: ["5h", "weekly"]
            case .window(let id, _): [id]
            }
        }
    }

    // Settings saved by older versions lack newer keys: keep the defaults for those.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Self()
        order = try c.decodeIfPresent([String].self, forKey: .order) ?? d.order
        disabled = try c.decodeIfPresent(Set<String>.self, forKey: .disabled) ?? d.disabled
        menuBar = try c.decodeIfPresent([String: Set<String>].self, forKey: .menuBar) ?? d.menuBar
        // Settings from before this key saved that default as if chosen. 0.2.0 marked it set up under
        // another key, which isn't read.
        if let chosen = try c.decodeIfPresent(Bool.self, forKey: .menuBarChosen) {
            menuBarChosen = chosen
        } else {
            menuBarChosen = menuBar != Self.oldDefault
            if !menuBarChosen { menuBar = [:] }
        }
        overview = try c.decodeIfPresent([String: Set<String>].self, forKey: .overview) ?? d.overview
        menuBarIcons = try c.decodeIfPresent(Bool.self, forKey: .menuBarIcons) ?? d.menuBarIcons
        remaining = try c.decodeIfPresent(Bool.self, forKey: .remaining) ?? d.remaining
        paceColors = try c.decodeIfPresent(Bool.self, forKey: .paceColors) ?? d.paceColors
        alerts = try c.decodeIfPresent(Bool.self, forKey: .alerts) ?? d.alerts
        alertAt = try c.decodeIfPresent(Int.self, forKey: .alertAt)
        mutedAlerts = try c.decodeIfPresent(Set<String>.self, forKey: .mutedAlerts) ?? d.mutedAlerts
        minutes = try c.decodeIfPresent(Int.self, forKey: .minutes) ?? d.minutes
        shortcut = c.contains(.shortcut) ? try c.decodeIfPresent(Shortcut.self, forKey: .shortcut) : d.shortcut
        trustedScripts = try c.decodeIfPresent([String: String].self, forKey: .trustedScripts) ?? d.trustedScripts

        if !c.contains(.menuBar), let bar = try? c.decodeIfPresent([String: LegacyBar].self, forKey: .bar) {
            menuBar = bar.mapValues(\.slots).filter { !$0.value.isEmpty }
        }
        if !c.contains(.overview), let hidden = try? c.decodeIfPresent(Set<String>.self, forKey: .hidden) {
            for id in hidden { overview[id] = [] }
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(order, forKey: .order)
        try c.encode(disabled, forKey: .disabled)
        try c.encode(menuBar, forKey: .menuBar)
        try c.encode(menuBarChosen, forKey: .menuBarChosen)
        try c.encode(overview, forKey: .overview)
        try c.encode(menuBarIcons, forKey: .menuBarIcons)
        try c.encode(remaining, forKey: .remaining)
        try c.encode(paceColors, forKey: .paceColors)
        try c.encode(alerts, forKey: .alerts)
        try c.encodeIfPresent(alertAt, forKey: .alertAt)
        try c.encode(mutedAlerts, forKey: .mutedAlerts)
        try c.encode(minutes, forKey: .minutes)
        try c.encode(shortcut, forKey: .shortcut)
        try c.encode(trustedScripts, forKey: .trustedScripts)
    }

    static let key = "preferences.v1"
    static func load() -> Self {
        // Settings saved while the app was called Bar, or ai-usage before that, carry over on first launch.
        let legacy = [AppInfo.previousIdentifier, "app.ai-usage.menubar"].lazy
            .compactMap { UserDefaults(suiteName: $0)?.data(forKey: key) }.first
        guard let data = UserDefaults.standard.data(forKey: key) ?? legacy,
              let value = try? JSONDecoder().decode(Self.self, from: data) else { return Self() }
        return value
    }

    func save() {
        UserDefaults.standard.set(try? JSONEncoder().encode(self), forKey: Self.key)
    }
}
