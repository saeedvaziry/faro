import AppKit
import Observation
import SwiftUI
import UserNotifications
import UsageCore

enum Page: Hashable {
    case overview, settings, scripts, provider(String), detail(String), confirm(String)
}

struct Reading {
    var usage: Usage?
    var issue: String?
    var date: Date?
    var busy = false
    var resetMessage: String?
}

@Observable @MainActor final class UsageStore {
    private static let support = AppInfo.supportDirectory()
    let scripts = support.appending(path: "Providers")
    let client = TerminalClient(directory: AppInfo.terminalDirectory())
    private(set) var catalog = Catalog()
    private(set) var readings: [String: Reading] = [:]
    var preferences = Preferences.load() {
        didSet {
            preferences.save()
            if preferences.minutes != oldValue.minutes { schedule() }
        }
    }
    private(set) var stack: [Page] = []
    private(set) var goingBack = false
    var current: Page { stack.last ?? .overview }
    var recording = false
    var shortcutError: String?
    var alertError: String?
    var lastChecked: Date?
    /// The menu bar panel's window, once SwiftUI has made it.
    @ObservationIgnored weak var window: NSWindow?
    @ObservationIgnored var setHotKey: ((Shortcut?) -> Bool)?
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var alerted: Set<String> = []

    var ordered: [Provider] {
        preferences.order.compactMap { id in catalog.providers.first { $0.id == id } }
    }
    var active: [Provider] { ordered.filter { trusted($0) } }
    var enabled: [Provider] { active.filter { !preferences.disabled.contains($0.id) } }
    var pinned: [Provider] { enabled.filter { !preferences.menuBarSlots($0.id).isEmpty } }
    var visible: [Provider] { enabled.filter { !preferences.overviewSlots($0.id).isEmpty } }
    var busy: Bool { readings.values.contains(where: \.busy) }

    func provider(_ id: String) -> Provider? { catalog.providers.first { $0.id == id } }

    enum Place { case menuBar, overview }

    func shows(_ id: String, _ slot: String, in place: Place) -> Bool {
        (place == .menuBar ? preferences.menuBarSlots(id) : preferences.overviewSlots(id)).contains(slot)
    }

    func show(_ on: Bool, _ id: String, _ slot: String, in place: Place) {
        var slots = place == .menuBar ? preferences.menuBarSlots(id) : preferences.overviewSlots(id)
        if on { slots.insert(slot) } else { slots.remove(slot) }
        if place == .menuBar {
            preferences.menuBar[id] = slots
            preferences.menuBarChosen = true
        } else { preferences.overview[id] = slots }
        if on, readings[id]?.usage == nil, let p = provider(id) { refresh(p) }
    }

    func showing(_ id: String, _ slot: String, in place: Place) -> Binding<Bool> {
        Binding(get: { self.shows(id, slot, in: place) }, set: { self.show($0, id, slot, in: place) })
    }

    func setEnabled(_ on: Bool, _ p: Provider) {
        if on {
            preferences.disabled.remove(p.id)
            refresh(p)
        } else { preferences.disabled.insert(p.id) }
    }
    func trusted(_ provider: Provider) -> Bool {
        provider.scriptURL == nil || Catalog.isShipped(provider)
            || preferences.trustedScripts[provider.id] == provider.fingerprint
    }

    func start() {
        reload()
        schedule()
        if setHotKey?(preferences.shortcut) == false { shortcutError = "Shortcut already in use." }
    }

    func reload() {
        catalog = Catalog(directory: scripts)
        ProviderKit.install(in: scripts)
        let ids = catalog.providers.map(\.id)
        let previous = preferences.order.filter(ids.contains)
        preferences.order = previous + ids.filter { !previous.contains($0) }
        setUpMenuBar()
        readings = readings.filter { id, _ in active.contains(where: { $0.id == id }) }
        refresh()
    }

    /// Pins the first installed provider. With none, the menu bar shows Faro's icon until one is
    /// installed or chosen.
    private func setUpMenuBar() {
        guard !preferences.menuBarChosen,
              let first = enabled.first(where: { client.executable(for: $0) != nil }) else { return }
        if preferences.menuBar.values.allSatisfy(\.isEmpty) { preferences.menuBar = [first.id: [Slot.urgent]] }
        preferences.menuBarChosen = true
    }

    /// Puts back the built-in providers whose scripts were deleted.
    func restoreBuiltins() {
        do { try Catalog.restore(catalog.missing, into: scripts) } catch { NSLog("Restore failed: \(error)") }
        reload()
    }

    func toggleTrust(_ provider: Provider) {
        if trusted(provider) {
            preferences.trustedScripts[provider.id] = nil
            readings[provider.id] = nil
        } else {
            preferences.trustedScripts[provider.id] = provider.fingerprint
            refresh(provider)
        }
    }

    func refresh() {
        // A provider shown nowhere is not polled.
        for p in enabled where !preferences.overviewSlots(p.id).isEmpty || !preferences.menuBarSlots(p.id).isEmpty {
            refresh(p)
        }
        lastChecked = Date()
    }

    func refresh(_ p: Provider, reset: Bool = false) {
        guard trusted(p), readings[p.id]?.busy != true else { return }
        let prior = readings[p.id]?.usage
        if reset && (prior?.resets ?? 0) <= 0 { return }
        guard client.executable(for: p) != nil else {
            readings[p.id] = Reading(issue: "\(p.cli) not found")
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
            } catch {
                next.issue = error.localizedDescription
                // Keep the last good reading on screen (and in the menu bar) rather than
                // blanking it; the detail page shows the problem.
                if !reset, let prior, let old = readings[p.id] { next.usage = prior; next.date = old.date }
            }
            guard catalog.providers.contains(where: { $0.fingerprint == p.fingerprint }), trusted(p) else { return }
            readings[p.id] = next
            lastChecked = Date()
            if let usage = next.usage { alert(p, usage: usage) }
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
        preferences.order.swapAt(a, b)
    }

    /// Puts a dragged provider in the place of the one it is over.
    func move(_ id: String, to target: String) {
        guard let from = preferences.order.firstIndex(of: id), let to = preferences.order.firstIndex(of: target),
              from != to else { return }
        var order = preferences.order
        order.remove(at: from)
        order.insert(id, at: to)
        preferences.order = order
    }

    // Notifications need a bundled app; a bare `swift run` binary has no bundle identifier.
    private var canNotify: Bool { Bundle.main.bundleIdentifier != nil }

    var alertsOn: Bool { preferences.alerts || preferences.alertAt != nil }

    func setAlerts(_ on: Bool) {
        alertError = nil
        guard on else { preferences.alerts = false; return }
        authorize { self.preferences.alerts = true }
    }

    /// Alert when a limit reaches this percentage used, or never.
    func setAlertAt(_ used: Int?) {
        alertError = nil
        guard let used else { preferences.alertAt = nil; return }
        authorize { self.preferences.alertAt = used }
    }

    private func authorize(then apply: @escaping @MainActor () -> Void) {
        guard canNotify else { alertError = "Alerts need the built app. Run it with Scripts/build.sh."; return }
        Task {
            let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
            if granted { apply() }
            else { alertError = "Allow notifications for \(AppInfo.name) in System Settings › Notifications." }
        }
    }

    /// Notifies once per window and pace state when a tool will run out before it refills, and
    /// once when a limit reaches the chosen percentage, until it drops back below it.
    private func alert(_ p: Provider, usage: Usage) {
        guard alertsOn, !preferences.mutedAlerts.contains(p.id), canNotify else { return }
        let now = Date()
        for limit in usage.limits {
            let meter = Meter(limit, preferences: preferences, now: now)
            let noun = meter.noun.prefix(1).uppercased() + meter.noun.dropFirst()
            var notified = false
            if preferences.alerts, meter.overPace, let end = meter.pace.runsOut, let refill = meter.pace.refills {
                let key = "\(p.id)|\(limit.id)|\(Int(refill.timeIntervalSince1970 / 600))|\(meter.pace.state.rawValue)"
                if alerted.insert(key).inserted {
                    let content = UNMutableNotificationContent()
                    if end <= now {
                        content.title = "\(p.name) reached a limit"
                        content.body = "\(noun) refills \(When.text(refill, now: now))."
                    } else {
                        content.title = "\(p.name) runs out \(When.text(end, now: now))"
                        content.body = "At this pace, \(meter.noun) runs out \(When.duration(refill.timeIntervalSince(end))) before it refills."
                    }
                    notify(key, content)
                    notified = true
                }
            }
            if let level = preferences.alertAt {
                let key = "\(p.id)|\(limit.id)|at\(level)"
                if limit.used < Double(level) {
                    alerted.remove(key)
                } else if alerted.insert(key).inserted, !notified {
                    // A pace alert for this limit just went out and says more; this one stays quiet.
                    let content = UNMutableNotificationContent()
                    content.title = meter.remaining ? "\(p.name) has \(meter.percent)% left" : "\(p.name) used \(meter.percent)%"
                    let refills = meter.refills(now: now)
                    content.body = refills == "—" ? "\(noun)." : "\(noun) refills \(refills)."
                    notify(key, content)
                }
            }
        }
    }

    private func notify(_ id: String, _ content: UNMutableNotificationContent) {
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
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
