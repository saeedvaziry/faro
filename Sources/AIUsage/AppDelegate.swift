import SwiftUI
import Carbon.HIToolbox
import UsageCore

private final class MenuPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let store = UsageStore()
    private let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let panel = MenuPanel(contentRect: NSRect(x: 0, y: 0, width: 374, height: 390),
                                  styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    private lazy var hotKey = HotKey { [weak self] in self?.toggle() }
    private var keyMonitor: Any?
    private var wantedHeight: CGFloat = 390

    func applicationDidFinishLaunching(_ notification: Notification) {
        status.button?.target = self
        status.button?.action = #selector(toggle)
        status.button?.setAccessibilityLabel("ai-usage")
        panel.delegate = self
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .utilityWindow
        let host = NSHostingView(rootView: MenuRoot(store: store) { [weak self] height in
            guard let self else { return }
            self.wantedHeight = height
            self.position()
        })
        host.sizingOptions = []
        panel.contentView = host
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            return self.keyDown(event)
        }
        store.updateBar = { [weak self] in self?.updateStatus() }
        store.setHotKey = { [weak self] in self?.hotKey.register($0) ?? false }
        store.start()
        updateStatus()
    }

    private func keyDown(_ event: NSEvent) -> NSEvent? {
        guard panel.isKeyWindow else { return event }
        if event.keyCode == kVK_Escape {
            if store.recording { store.cancelRecording() }
            else if store.current != .overview { store.back() }
            else { panel.orderOut(nil) }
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

    private func updateStatus() {
        let (image, hint) = Brand.statusImage(for: store)
        status.button?.image = image
        status.button?.toolTip = hint
        status.button?.setAccessibilityValue(hint)
        // Variable-width status items settle after AppKit lays out the new image.
        if panel.isVisible { DispatchQueue.main.async { [weak self] in self?.position() } }
    }

    @objc private func toggle() {
        if panel.isVisible { panel.orderOut(nil); return }
        store.home()
        position()
        panel.makeKeyAndOrderFront(nil)
    }

    private func position() {
        guard let button = status.button, let window = button.window,
              let screen = window.screen ?? NSScreen.main else { return }
        let anchor = window.convertToScreen(button.convert(button.bounds, to: nil))
        let area = screen.visibleFrame.insetBy(dx: 8, dy: 6)
        let width = panel.frame.width
        let height = min(ceil(wantedHeight), area.height)
        let x = min(max(area.minX, anchor.midX - width / 2), area.maxX - width)
        let frame = NSRect(x: round(x), y: area.maxY - height, width: width, height: height)
        guard panel.frame != frame else { return }
        panel.setFrame(frame, display: true)
        panel.invalidateShadow()
    }

    func windowDidResignKey(_ notification: Notification) {
        store.cancelRecording()
        panel.orderOut(nil)
    }
}
