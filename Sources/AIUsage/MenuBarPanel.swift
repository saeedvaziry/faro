import AppKit

/// Opens and closes MenuBarExtra's panel from code, for the keyboard shortcut and Escape.
///
/// SwiftUI has no API for it. Up to macOS 26 a click on the item's button toggles the panel. From
/// macOS 27 SwiftUI presents the panel through the status item's expanded interface session and
/// leaves the button's action empty, so a simulated click does nothing. That session is SPI: every
/// call checks that the method is there, and falls back to the click.
@MainActor enum MenuBarPanel {
    private static let begin = NSSelectorFromString("_beginExpandedInterfaceSession:")
    private static let session = NSSelectorFromString("expandedInterfaceSession")
    private static let cancel = NSSelectorFromString("cancel")

    /// The item MenuBarExtra put in the menu bar.
    static var statusItem: NSStatusItem? {
        for window in NSApp.windows where window.responds(to: NSSelectorFromString("statusItem")) {
            if let item = window.value(forKey: "statusItem") as? NSStatusItem, item.button != nil { return item }
        }
        return nil
    }

    static func open() {
        guard let item = statusItem else { return }
        if item.responds(to: begin), let implementation = item.method(for: begin) {
            typealias Begin = @convention(c) (NSStatusItem, Selector, TimeInterval) -> Void
            // The latest possible time, so the session doesn't take it for a repeat of the last click.
            unsafeBitCast(implementation, to: Begin.self)(item, begin, .greatestFiniteMagnitude)
        } else {
            item.button?.performClick(nil)
        }
    }

    static func close() {
        guard let item = statusItem else { return }
        if item.responds(to: session) {
            if let current = item.value(forKey: "expandedInterfaceSession") as AnyObject?,
               current.responds(to: cancel) {
                _ = current.perform(cancel)
            }
        } else {
            item.button?.performClick(nil)
        }
    }
}
