import SwiftUI
import UsageCore

@MainActor enum Brand {
    private static var icons: [String: NSImage] = [:]

    static func image(_ name: String) -> NSImage {
        if let cached = icons[name] { return cached }
        let asset = Bundle.module.url(forResource: name, withExtension: "svg", subdirectory: "Icons")
            .flatMap(NSImage.init(contentsOf:))
        let image = asset ?? NSImage(systemSymbolName: name, accessibilityDescription: nil)
            ?? NSImage(systemSymbolName: "sparkles", accessibilityDescription: nil)!
        image.isTemplate = true
        icons[name] = image
        return image
    }

    static func color(_ icon: String) -> Color {
        switch icon {
        case "claude": Color(red: 0.87, green: 0.41, blue: 0.24)
        case "codex": Color(red: 0.12, green: 0.51, blue: 0.97)
        case "grok": .primary
        case "antigravity": Color(red: 0.43, green: 0.36, blue: 0.92)
        case "opencode": Color(red: 0.04, green: 0.60, blue: 0.53)
        case "copilot": Color(red: 0.81, green: 0.25, blue: 0.50)
        default: .accentColor
        }
    }

    static func statusImage(for store: UsageStore) -> (NSImage, String) {
        let font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        var width: CGFloat = 0
        var descriptions = [String]()
        var components: [(CGFloat, NSImage, NSAttributedString)] = []
        for p in store.pinned {
            let limits = store.display(p).limits(in: store.readings[p.id]?.usage)
            let labels = limits.map { limit in
                limit.map { "\($0.percent(remaining: store.preferences.remaining))%" } ?? "–"
            }
            let value = labels.joined(separator: " / ")
            let text = NSAttributedString(string: value, attributes: [.font: font, .foregroundColor: NSColor.black])
            if width > 0 { width += 9 }
            components.append((width, image(p.icon), text))
            width += 16 + (value.isEmpty ? 0 : ceil(text.size().width) + 4)
            let details = zip(limits, labels).map { "\($0?.label ?? ""): \($1)" }.joined(separator: ", ")
            descriptions.append(p.name + (details.isEmpty ? "" : " — " + details))
        }
        guard !components.isEmpty else { return (image("gauge.with.dots.needle.67percent"), "ai-usage") }
        let items = components
        let result = NSImage(size: NSSize(width: width, height: 20), flipped: false) { _ in
            for (x, icon, text) in items {
                icon.draw(in: NSRect(x: x, y: 2, width: 16, height: 16))
                text.draw(at: NSPoint(x: x + 20, y: floor((20 - text.size().height) / 2)))
            }
            return true
        }
        result.isTemplate = true
        return (result, descriptions.joined(separator: "\n"))
    }
}

struct ProviderIcon: View {
    let provider: Provider
    var size: CGFloat = 21
    var body: some View {
        Image(nsImage: Brand.image(provider.icon))
            .resizable().renderingMode(.template).scaledToFit()
            .foregroundStyle(Brand.color(provider.icon))
            .frame(width: size, height: size).accessibilityHidden(true)
    }
}

struct AppMark: View {
    var body: some View {
        ZStack {
            ForEach(0..<2, id: \.self) { i in
                Circle().trim(from: 0, to: i == 0 ? 0.79 : 0.58)
                    .stroke(i == 0 ? Color.blue : Color.teal, style: StrokeStyle(lineWidth: 3.2, lineCap: .round))
                    .padding(i == 0 ? 2 : 7).rotationEffect(.degrees(-90))
            }
        }.frame(width: 27, height: 27).accessibilityHidden(true)
    }
}
