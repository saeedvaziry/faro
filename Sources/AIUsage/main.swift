import SwiftUI

if let status = ProviderCommand.run(CommandLine.arguments) { exit(status) }
BarApp.main()

/// The app lives in the menu bar. SwiftUI's MenuBarExtra owns the item and its
/// panel, so placement, the item's highlight and dismissal are the system's own.
struct BarApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        MenuBarExtra {
            MenuRoot(store: delegate.store)
        } label: {
            StatusLabel(store: delegate.store)
        }
        .menuBarExtraStyle(.window)
    }
}

/// The menu bar item: the chosen windows' percentages, redrawn as readings change.
struct StatusLabel: View {
    let store: UsageStore

    var body: some View {
        let (image, hint) = Brand.statusImage(for: store)
        Image(nsImage: image)
            .accessibilityLabel(AppInfo.name)
            .accessibilityValue(hint)
    }
}
