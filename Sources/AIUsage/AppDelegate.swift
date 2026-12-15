import SwiftUI
import Carbon.HIToolbox
import UsageCore

/// App-wide behaviour MenuBarExtra does not cover: the keyboard shortcut that
/// opens the panel, the item's right-click menu, and keys inside the panel.
@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    let store = UsageStore()
    private lazy var hotKey = HotKey { [weak self] in self?.togglePanel() }
    private var monitor: Any?

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .rightMouseDown, .leftMouseDown]) { [weak self] event in
            self?.handle(event) ?? event
        }
        let center = NotificationCenter.default
        center.addObserver(forName: NSWindow.didBecomeKeyNotification, object: nil, queue: .main) { [weak self] note in
            let id = (note.object as AnyObject?).map(ObjectIdentifier.init)
            MainActor.assumeIsolated { self?.panelChanged(id, opened: true) }
        }
        center.addObserver(forName: NSWindow.didResignKeyNotification, object: nil, queue: .main) { [weak self] note in
            let id = (note.object as AnyObject?).map(ObjectIdentifier.init)
            MainActor.assumeIsolated { self?.panelChanged(id, opened: false) }
        }
        store.setHotKey = { [weak self] in self?.hotKey.register($0) ?? false }
        store.start()
        Updates.shared.start()
    }

    private func togglePanel() {
        if store.window?.isVisible == true { MenuBarPanel.close() } else { MenuBarPanel.open() }
    }

    /// The button MenuBarExtra put in the menu bar.
    private var statusButton: NSStatusBarButton? {
        for window in NSApp.windows {
            if let button = Self.find(in: window.contentView) { return button }
        }
        return nil
    }

    private static func find(in view: NSView?) -> NSStatusBarButton? {
        guard let view else { return nil }
        if let button = view as? NSStatusBarButton { return button }
        for sub in view.subviews { if let found = find(in: sub) { return found } }
        return nil
    }

    private func panelChanged(_ id: ObjectIdentifier?, opened: Bool) {
        guard let window = store.window, id == ObjectIdentifier(window) else { return }
        if opened {
            // Reopen where the user left off, except on a reset confirmation:
            // reopening should never land one click away from spending a reset.
            if case .confirm = store.current { store.back() }
        } else {
            store.cancelRecording()
        }
    }

    private func handle(_ event: NSEvent) -> NSEvent? {
        if event.type != .keyDown {
            // A right click (or Control-click) on the item opens the app menu.
            guard let button = statusButton, event.window === button.window,
                  event.type == .rightMouseDown || event.modifierFlags.contains(.control) else { return event }
            showAppMenu(from: button)
            return nil
        }
        guard event.window != nil, event.window === store.window else { return event }
        if event.keyCode == kVK_Escape {
            if store.recording { store.cancelRecording() }
            else if store.current != .overview { store.back() }
            else { MenuBarPanel.close() }
            return nil
        }
        if store.recording {
            if let shortcut = Shortcut.capture(event) { store.applyShortcut(shortcut) }
            else { store.shortcutError = "Use ⌘, ⌥ or ⌃ with a letter, digit or Space." }
            return nil
        }
        if event.modifierFlags.contains(.command) && event.charactersIgnoringModifiers == "r" {
            store.refresh()
            return nil
        }
        return event
    }

    private func showAppMenu(from button: NSStatusBarButton) {
        if store.window?.isVisible == true { MenuBarPanel.close() }
        let menu = NSMenu()
        let update = NSMenuItem(title: "Check for Updates…", action: #selector(checkForUpdates), keyEquivalent: "")
        update.target = self
        // Local builds have no update feed: the item stays, disabled, so the menu looks the same.
        update.isEnabled = Updates.shared.isAvailable && Updates.shared.canCheck
        if !Updates.shared.isAvailable { update.toolTip = "Only released builds update themselves." }
        menu.autoenablesItems = false
        menu.addItem(update)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit \(AppInfo.name)", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.height + 5), in: button)
    }

    @objc private func checkForUpdates() { Updates.shared.check() }
}
