import SwiftUI
import UsageCore

struct MenuRoot: View {
    let store: UsageStore
    let resize: (CGFloat) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var solid

    var body: some View {
        let page = store.current
        VStack(spacing: 0) {
            header.frame(height: 57).padding(.horizontal, 18)
            ScrollView(.vertical) {
                content(page)
                    .padding(.horizontal, 12).padding(.bottom, 12)
                    .frame(maxWidth: .infinity)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                        // An outgoing page can still report geometry during its slide.
                        guard store.current == page, height > 0 else { return }
                        resize(min(630, height + 57))
                    }
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .id(page)
            .transition(reduceMotion ? .opacity : .asymmetric(
                insertion: .move(edge: store.goingBack ? .leading : .trailing).combined(with: .opacity),
                removal: .opacity))
            .clipped()
        }
        .animation(reduceMotion ? nil : .smooth(duration: 0.24), value: store.current)
        .background { if solid { Color(nsColor: .windowBackgroundColor) } }
        .clipShape(.rect(cornerRadius: 25))
        .glassEffect(.regular, in: .rect(cornerRadius: 25))
    }

    private var header: some View {
        HStack(spacing: 9) {
            if store.current == .overview {
                AppMark()
                Text("ai-usage").font(.system(size: 19, weight: .bold, design: .rounded))
                Spacer()
                IconButton("Refresh", "arrow.clockwise", busy: store.busy) { store.refresh() }
                IconButton("Settings", "gearshape") { store.push(.settings) }
            } else {
                IconButton("Back", "chevron.left") { store.back() }
                if let p = provider { ProviderIcon(provider: p) }
                Text(title).font(.system(size: 16, weight: .semibold)).lineLimit(1)
                Spacer()
                if let p = provider, store.current == .detail(p.id) {
                    IconButton("Refresh \(p.name)", "arrow.clockwise", busy: store.readings[p.id]?.busy == true) { store.refresh(p) }
                }
            }
        }
    }

    private var provider: Provider? {
        switch store.current {
        case .detail(let id), .confirm(let id): store.catalog.providers.first { $0.id == id }
        default: nil
        }
    }

    private var title: String {
        switch store.current {
        case .overview: "ai-usage"
        case .settings: "Settings"
        case .bar: "Menu bar"
        case .layout: "Menu layout"
        case .scripts: "Lua providers"
        case .detail, .confirm: provider?.name ?? "Provider"
        }
    }

    @ViewBuilder private func content(_ page: Page) -> some View {
        switch page {
        case .overview: Overview(store: store)
        case .settings, .bar, .layout, .scripts: SettingsPages(store: store, page: page)
        case .detail(let id), .confirm(let id):
            if let p = store.catalog.providers.first(where: { $0.id == id }) {
                ProviderDetails(store: store, provider: p, confirming: page == .confirm(id))
            }
        }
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
                else { Image(systemName: symbol).font(.system(size: 15, weight: .medium)) }
            }.frame(width: 29, height: 29).contentShape(Circle())
        }
        .buttonStyle(HoverStyle(radius: 15)).disabled(busy).help(label).accessibilityLabel(label)
    }
}

struct HoverStyle: ButtonStyle {
    var radius: CGFloat = 12
    @State private var hovered = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(.rect(cornerRadius: radius))
            .background(.primary.opacity(configuration.isPressed ? 0.13 : (hovered ? 0.065 : 0)),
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
