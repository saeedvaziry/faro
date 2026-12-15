import SwiftUI
import UsageCore

/// The menu panel. Every page has the same header, scrolling content and footer.
struct MenuRoot: View {
    let store: UsageStore
    /// The page's natural height, capped; MenuBarExtra sizes its window to it.
    @State private var height: CGFloat = 390
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var solid

    var body: some View {
        ZStack(alignment: .top) { page(store.current) }
            .animation(reduceMotion ? nil : .smooth(duration: 0.24), value: store.current)
            .frame(width: Theme.width, height: height)
            .background(Color(nsColor: .windowBackgroundColor).opacity(solid ? 1 : 0))
            .background(WindowReader { store.window = $0 })
    }

    private func page(_ page: Page) -> some View {
        VStack(spacing: 0) {
            header(page).frame(height: Theme.header)
            ScrollView(.vertical) {
                content(page)
                    .padding(.bottom, 2)
                    .frame(maxWidth: .infinity)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                        // An outgoing page can still report geometry during its slide.
                        guard store.current == page, height > 0 else { return }
                        self.height = ceil(min(Theme.maxHeight, height + Theme.header + Theme.footer))
                    }
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            footer(page)
        }
        .padding(.horizontal, Theme.inset)
        .id(page)
        .transition(reduceMotion ? .opacity : .asymmetric(
            insertion: .move(edge: store.goingBack ? .leading : .trailing).combined(with: .opacity),
            removal: .opacity))
    }

    private var provider: Provider? {
        switch store.current {
        case .detail(let id), .confirm(let id), .provider(let id): store.provider(id)
        default: nil
        }
    }

    @ViewBuilder private func header(_ page: Page) -> some View {
        HStack(spacing: 8) {
            if page == .overview {
                Text("Usage").padding(.leading, Theme.pad)
            } else {
                IconButton("Back", "chevron.left") { store.back() }
                if let p = provider { ProviderTile(provider: p, size: 20) }
                Text(title(page))
            }
            Spacer()
            switch page {
            case .overview:
                IconButton("Refresh", "arrow.clockwise", busy: store.busy) { store.refresh() }
                IconButton("Settings", "slider.horizontal.3") { store.push(.settings) }
            case .detail:
                if let p = provider {
                    IconButton("Refresh \(p.name)", "arrow.clockwise", busy: store.readings[p.id]?.busy == true) {
                        store.refresh(p)
                    }
                }
            default: EmptyView()
            }
        }
        .font(.system(size: 14, weight: .semibold)).lineLimit(1)
        // Icon buttons are wider than their glyphs; this puts the last glyph's
        // edge on the content edge, like the trailing controls in the rows below.
        .padding(.trailing, Theme.pad - 6)
    }

    private func title(_ page: Page) -> String {
        switch page {
        case .overview: "Usage"
        case .settings: "Settings"
        case .scripts: "Lua providers"
        case .detail, .provider: provider?.name ?? "Provider"
        case .confirm: "Use a reset"
        }
    }

    @ViewBuilder private func content(_ page: Page) -> some View {
        switch page {
        case .overview: Overview(store: store)
        case .settings, .scripts, .provider: SettingsPages(store: store, page: page)
        case .detail(let id), .confirm(let id):
            if let p = store.catalog.providers.first(where: { $0.id == id }) {
                ProviderDetails(store: store, provider: p, confirming: page == .confirm(id))
            }
        }
    }

    private func footer(_ page: Page) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0).frame(height: 1)
            HStack(spacing: 14) {
                footerContent(page)
            }
            .font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
            .padding(.horizontal, Theme.pad).frame(height: 30)
        }
        .padding(.top, 4)
    }

    @ViewBuilder private func footerContent(_ page: Page) -> some View {
        switch page {
        case .overview:
            if let version = Updates.shared.waitingVersion {
                Button("Update to \(version)") { Updates.shared.check() }.buttonStyle(.plain)
                    .foregroundStyle(.tint).fontWeight(.medium).disabled(!Updates.shared.canCheck)
            }
            Spacer()
            if store.busy {
                Text("Checking limits…")
            } else if let date = store.lastChecked {
                TimelineView(.periodic(from: date, by: 60)) { context in
                    let minutes = Int(context.date.timeIntervalSince(date) / 60)
                    Text(minutes < 1 ? "Updated just now" : "Updated \(minutes) min ago")
                }
            }
        case .detail(let id), .confirm(let id):
            if let date = store.readings[id]?.date {
                Text("Read at \(date.formatted(date: .omitted, time: .shortened))")
            } else {
                Text("Not read yet")
            }
            Spacer()
            if let p = provider { Text(p.command).truncationMode(.middle).help(p.command) }
        case .settings:
            Text("\(AppInfo.name) \(AppInfo.version)")
            Spacer()
            Button("Lua providers") { store.push(.scripts) }.buttonStyle(.plain).foregroundStyle(.primary)
            Button("Quit") { NSApplication.shared.terminate(nil) }.buttonStyle(.plain).foregroundStyle(.primary)
                .fontWeight(.medium)
        case .provider:
            Text("Right-click a bar to change this anywhere")
            Spacer()
        case .scripts:
            Text("~/Library/Application Support/\(AppInfo.folder)/Providers").truncationMode(.middle)
            Spacer()
        }
    }
}

/// Hands over the window a view is in, once it has one.
private struct WindowReader: NSViewRepresentable {
    let found: (NSWindow) -> Void
    func makeNSView(context: Context) -> NSView { Probe(found: found) }
    func updateNSView(_ view: NSView, context: Context) {}

    private final class Probe: NSView {
        let found: (NSWindow) -> Void
        init(found: @escaping (NSWindow) -> Void) { self.found = found; super.init(frame: .zero) }
        required init?(coder: NSCoder) { nil }
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let window { found(window) }
        }
    }
}
