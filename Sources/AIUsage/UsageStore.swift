import AppKit
import Observation
import UsageCore

enum Page: Hashable {
    case overview, settings, bar, layout, scripts, detail(String), confirm(String)
}

struct Reading {
    var usage: Usage?
    var issue: String?
    var date: Date?
    var busy = false
    var resetMessage: String?
}

@Observable @MainActor final class UsageStore {
    private static let support = URL.applicationSupportDirectory.appending(path: "ai-usage")
    let scripts = support.appending(path: "Providers")
    let client = TerminalClient(directory: support.appending(path: "Terminal"))
    private(set) var catalog = Catalog()
    private(set) var readings: [String: Reading] = [:]
    var preferences = Preferences.load() {
        didSet {
            preferences.save()
            if preferences.minutes != oldValue.minutes { schedule() }
            updateBar?()
        }
    }
    private(set) var stack: [Page] = []
    private(set) var goingBack = false
    var current: Page { stack.last ?? .overview }
    var recording = false
    var shortcutError: String?
    var lastChecked: Date?
    @ObservationIgnored var updateBar: (() -> Void)?
    @ObservationIgnored var setHotKey: ((Shortcut?) -> Bool)?
    @ObservationIgnored private var timer: Timer?

    var ordered: [Provider] {
        preferences.order.compactMap { id in catalog.providers.first { $0.id == id } }
    }
    var active: [Provider] { ordered.filter { trusted($0) } }
    var pinned: [Provider] { active.filter { display($0) != .hidden } }
    var visible: [Provider] {
        let list = active.filter { !preferences.hidden.contains($0.id) }
        switch preferences.sort {
        case .manual: return list
        case .name: return list.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        case .usage: return list.sorted { highest($0) > highest($1) }
        }
    }
    var busy: Bool { readings.values.contains(where: \.busy) }

    func display(_ provider: Provider) -> BarDisplay { preferences.bar[provider.id] ?? .hidden }
    func trusted(_ provider: Provider) -> Bool {
        provider.scriptURL == nil || preferences.trustedScripts[provider.id] == provider.fingerprint
    }
    func hiddenLimits(_ provider: Provider) -> Set<String> {
        // Keep the overview to one pair per provider until the user chooses more.
        preferences.hiddenLimits[provider.id] ?? Set((readings[provider.id]?.usage?.limits ?? []).dropFirst(2).map(\.id))
    }
    func limits(_ provider: Provider) -> [Limit] {
        let hidden = hiddenLimits(provider)
        return readings[provider.id]?.usage?.limits.filter { !hidden.contains($0.id) } ?? []
    }
    private func highest(_ provider: Provider) -> Double { limits(provider).map(\.used).max() ?? -1 }

    func start() {
        reload()
        schedule()
        if setHotKey?(preferences.shortcut) == false { shortcutError = "Shortcut already in use." }
    }

    func reload() {
        catalog = Catalog(directory: scripts)
        let ids = catalog.providers.map(\.id)
        let previous = preferences.order.filter(ids.contains)
        preferences.order = previous + ids.filter { !previous.contains($0) }
        readings = readings.filter { id, _ in active.contains(where: { $0.id == id }) }
        refresh()
    }

    func toggleTrust(_ provider: Provider) {
        if trusted(provider) {
            preferences.trustedScripts[provider.id] = nil
            readings[provider.id] = nil
        } else {
            preferences.trustedScripts[provider.id] = provider.fingerprint
            refresh(provider)
        }
        updateBar?()
    }

    func refresh() {
        for p in active where !preferences.hidden.contains(p.id) || display(p) != .hidden { refresh(p) }
        lastChecked = Date()
    }

    func refresh(_ p: Provider, reset: Bool = false) {
        guard trusted(p), readings[p.id]?.busy != true else { return }
        let prior = readings[p.id]?.usage
        if reset && (prior?.resets ?? 0) <= 0 { return }
        guard client.executable(for: p) != nil else {
            readings[p.id] = Reading(issue: "\(p.cli) not found")
            updateBar?()
            return
        }
        readings[p.id, default: Reading()].busy = true
        Task {
            var next = Reading()
            if reset, let prior {
                do {
                    try await client.reset(p, usage: prior)
                    next.resetMessage = "Reset confirmed by \(p.name)."
                } catch { next.resetMessage = error.localizedDescription }
            }
            do {
                next.usage = try await client.fetch(p)
                next.date = Date()
            } catch { next.issue = error.localizedDescription }
            guard catalog.providers.contains(where: { $0.fingerprint == p.fingerprint }), trusted(p) else { return }
            readings[p.id] = next
            lastChecked = Date()
            updateBar?()
        }
    }

    private func schedule() {
        timer?.invalidate()
        guard preferences.minutes > 0 else { return }
        timer = Timer.scheduledTimer(withTimeInterval: Double(preferences.minutes * 60), repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
        timer?.tolerance = 20
    }

    func move(_ provider: Provider, by offset: Int) {
        let ids = active.map(\.id)
        guard let i = ids.firstIndex(of: provider.id), ids.indices.contains(i + offset),
              let a = preferences.order.firstIndex(of: provider.id),
              let b = preferences.order.firstIndex(of: ids[i + offset]) else { return }
        preferences.sort = .manual
        preferences.order.swapAt(a, b)
    }

    func push(_ page: Page) {
        cancelRecording()
        goingBack = false
        stack.append(page)
    }
    func back() {
        cancelRecording()
        goingBack = true
        _ = stack.popLast()
    }
    func home() {
        cancelRecording()
        goingBack = true
        stack.removeAll()
    }

    func record() {
        shortcutError = nil
        _ = setHotKey?(nil)
        recording = true
    }
    func cancelRecording() {
        if recording { applyShortcut(preferences.shortcut) }
    }
    func applyShortcut(_ shortcut: Shortcut?) {
        recording = false
        if setHotKey?(shortcut) == true {
            shortcutError = nil
            preferences.shortcut = shortcut
        } else {
            shortcutError = "Shortcut already in use. Try another."
            _ = setHotKey?(preferences.shortcut)
        }
    }
}
