import SwiftUI
import UsageCore

@MainActor enum Brand {
    private static var icons: [String: NSImage] = [:]

    static func image(_ name: String) -> NSImage {
        if let cached = icons[name] { return cached }
        let asset = Bundle.app.url(forResource: name, withExtension: "svg", subdirectory: "Icons")
            .flatMap(NSImage.init(contentsOf:))
        let image = asset ?? NSImage(systemSymbolName: name, accessibilityDescription: nil)
            ?? NSImage(systemSymbolName: "sparkles", accessibilityDescription: nil)!
        image.isTemplate = true
        icons[name] = image
        return image
    }

    static func statusImage(for store: UsageStore) -> (NSImage, String) {
        let font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.black]
        // Values take their natural width. The panel stays where it opened while
        // it is open (see AppDelegate.position), so a changing width never moves it.
        let slash = NSAttributedString(string: "/", attributes: attributes)
        let slashWidth = ceil(slash.size().width) + 6
        let icons = store.preferences.menuBarIcons
        let now = Date()
        var width: CGFloat = 0
        var descriptions = [String]()
        var items: [(icon: NSImage?, x: CGFloat, values: [NSAttributedString])] = []
        // Like the overview, leave out a pinned CLI that isn't installed.
        for p in store.pinned where store.readings[p.id]?.issue?.hasSuffix("not found") != true {
            let usage = store.readings[p.id]?.usage
            let slots = Slot.limits(store.preferences.menuBarSlots(p.id), in: usage, now: now)
            let labels = slots.map { $0.limit.map { "\($0.percent(remaining: store.preferences.remaining))%" } ?? "–" }
            if width > 0 { width += 8 }
            items.append((icons ? image(p.icon) : nil, width, labels.map { NSAttributedString(string: $0, attributes: attributes) }))
            if icons { width += 16 + 3 }
            width += labels.reduce(0) { $0 + ceil(NSAttributedString(string: $1, attributes: attributes).size().width) }
                + CGFloat(max(0, labels.count - 1)) * slashWidth
            let details = zip(slots, labels).map { "\(Slot.title($0.id, in: usage)): \($1)" }.joined(separator: ", ")
            descriptions.append(p.name + (details.isEmpty ? "" : " — " + details))
        }
        guard !items.isEmpty else { return (image("gauge.with.dots.needle.67percent"), AppInfo.name) }
        let result = NSImage(size: NSSize(width: width, height: 20), flipped: false) { _ in
            for item in items {
                var x = item.x
                if let icon = item.icon {
                    icon.draw(in: NSRect(x: x, y: 2, width: 16, height: 16))
                    x += 19
                }
                for (index, value) in item.values.enumerated() {
                    if index > 0 {
                        slash.draw(at: NSPoint(x: x + 3, y: floor((20 - slash.size().height) / 2)))
                        x += slashWidth
                    }
                    let size = value.size()
                    value.draw(at: NSPoint(x: x, y: floor((20 - size.height) / 2)))
                    x += ceil(size.width)
                }
            }
            return true
        }
        result.isTemplate = true
        return (result, descriptions.joined(separator: "\n"))
    }
}

enum AppInfo {
    static let name = "Faro"
    static var isDev: Bool { Bundle.main.bundleIdentifier != "com.withfaro.app" }
    static var folder: String { isDev ? "Faro Dev" : "Faro" }
    /// Faro was called Bar: its settings and providers carry over on the first launch.
    static var previousIdentifier: String { isDev ? "com.usebar.dev" : "com.usebar.app" }
    private static var previousFolder: URL {
        URL.applicationSupportDirectory.appending(path: isDev ? "Bar Dev" : "Bar")
    }
    static var version: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String).map { isDev ? "\($0) dev" : $0 } ?? "dev"
    }

    private static let legacy = URL.applicationSupportDirectory.appending(path: "ai-usage")

    /// The app's support folder. The first launch copies Lua providers from the folder
    /// used while the app was called Bar, or before that ai-usage.
    static func supportDirectory() -> URL {
        let url = URL.applicationSupportDirectory.appending(path: folder)
        let files = FileManager.default
        let scripts = url.appending(path: "Providers")
        if !files.fileExists(atPath: scripts.path),
           let old = [previousFolder, legacy].map({ $0.appending(path: "Providers") })
               .first(where: { files.fileExists(atPath: $0.path) }) {
            try? files.createDirectory(at: url, withIntermediateDirectories: true)
            try? files.copyItem(at: old, to: scripts)
        }
        return url
    }

    /// Where CLIs run. CLIs such as Claude Code ask to trust each new folder, so
    /// keep the folder they already trust and share one between dev and release.
    static func terminalDirectory() -> URL {
        let earlier = [legacy, URL.applicationSupportDirectory.appending(path: "Bar")].map { $0.appending(path: "Terminal") }
        if let old = earlier.first(where: { FileManager.default.fileExists(atPath: $0.path) }) { return old }
        return URL.applicationSupportDirectory.appending(path: "Faro/Terminal")
    }
}
