import Foundation
import UsageCore

enum BarDisplay: Codable, Hashable {
    case hidden, icon, automatic, fiveHour, weekly, both, window(String, String)

    var title: String {
        switch self {
        case .hidden: "Hidden"
        case .icon: "Icon only"
        case .automatic: "First limit"
        case .fiveHour: "5 hours"
        case .weekly: "Weekly"
        case .both: "5 hours + weekly"
        case .window(_, let name): name
        }
    }

    func limits(in usage: Usage?) -> [Limit?] {
        let five = usage?.limits.first { $0.id == "5h" }
        let week = usage?.limits.first { $0.id == "weekly" }
        switch self {
        case .hidden, .icon: return []
        case .automatic: return [usage?.limits.first]
        case .fiveHour: return [five]
        case .weekly: return [week]
        case .both: return [five, week]
        case .window(let id, _): return [usage?.limits.first { $0.id == id }]
        }
    }
}

enum SortOrder: String, Codable, CaseIterable {
    case manual = "Custom order", name = "Name", usage = "Most used"
}

struct Preferences: Codable {
    var order: [String] = []
    var hidden: Set<String> = []
    var hiddenLimits: [String: Set<String>] = [:]
    var bar: [String: BarDisplay] = ["claude": .automatic, "codex": .automatic]
    var sort = SortOrder.manual
    var remaining = false
    var showResetTimes = true
    var showResetCounts = true
    var minutes = 15
    var shortcut: Shortcut? = .standard
    var trustedScripts: [String: String] = [:]

    static let key = "preferences.v1"
    static func load() -> Self {
        guard let data = UserDefaults.standard.data(forKey: key),
              let value = try? JSONDecoder().decode(Self.self, from: data) else { return Self() }
        return value
    }

    func save() {
        UserDefaults.standard.set(try? JSONEncoder().encode(self), forKey: Self.key)
    }
}
