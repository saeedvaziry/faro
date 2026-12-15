import AppKit
import Combine
import Sparkle

/// Updates of the app itself, through Sparkle.
///
/// Only a released copy updates: one whose Info.plist names an appcast and the key updates are
/// signed with, which Scripts/release.sh writes there. Local builds have neither, and nothing here
/// does anything for them.
@MainActor @Observable final class Updates: NSObject {
    static let shared = Updates()

    /// Whether this copy updates itself.
    let isAvailable: Bool
    /// `0.2.0` or `0.2.0-beta.57`. A beta follows the betas after it; a release only takes releases.
    let version: String

    private(set) var canCheck = false
    private(set) var downloadsAutomatically = false
    /// An update found by a scheduled check. The overview footer offers it instead of Sparkle
    /// opening a window on its own, which suits an app that lives in the menu bar.
    private(set) var waitingVersion: String?

    @ObservationIgnored private var controller: SPUStandardUpdaterController?
    @ObservationIgnored private var observations = Set<AnyCancellable>()

    override private init() {
        let info = Bundle.main.infoDictionary ?? [:]
        version = info["CFBundleShortVersionString"] as? String ?? ""
        let feed = info["SUFeedURL"] as? String ?? "", key = info["SUPublicEDKey"] as? String ?? ""
        isAvailable = !feed.isEmpty && !key.isEmpty
        super.init()
    }

    /// Starts scheduled checks. Call once, after launch.
    func start() {
        guard isAvailable, controller == nil else { return }
        let controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: self, userDriverDelegate: self)
        self.controller = controller
        let updater = controller.updater
        updater.publisher(for: \.canCheckForUpdates).receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.canCheck = $0 }.store(in: &observations)
        updater.publisher(for: \.automaticallyDownloadsUpdates).receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.downloadsAutomatically = $0 }.store(in: &observations)
        do { try updater.start() } catch { NSLog("Updates are unavailable: \(error.localizedDescription)") }
    }

    /// Checks because someone asked, or shows the update that is waiting.
    func check() {
        guard let controller, controller.updater.canCheckForUpdates else { return }
        // An accessory app is not in front by itself, and Sparkle's window would open behind others.
        NSApp.activate()
        controller.checkForUpdates(nil)
    }

    func setDownloadsAutomatically(_ on: Bool) {
        controller?.updater.automaticallyDownloadsUpdates = on
    }
}

extension Updates: SPUUpdaterDelegate {
    nonisolated func allowedChannels(for updater: SPUUpdater) -> Set<String> {
        MainActor.assumeIsolated { version.contains("-beta.") ? ["beta"] : [] }
    }

    nonisolated func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        let found = item.displayVersionString
        MainActor.assumeIsolated { waitingVersion = found }
    }

    nonisolated func updater(_ updater: SPUUpdater, didAbortWithError error: Error) {
        MainActor.assumeIsolated { waitingVersion = nil }
    }
}

extension Updates: SPUStandardUserDriverDelegate {
    nonisolated var supportsGentleScheduledUpdateReminders: Bool { true }

    nonisolated func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool) -> Bool {
        false
    }

    nonisolated func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState) {
        let found = update.displayVersionString
        MainActor.assumeIsolated { waitingVersion = handleShowingUpdate ? nil : found }
    }

    nonisolated func standardUserDriverDidReceiveUserAttention(forUpdate update: SUAppcastItem) {
        MainActor.assumeIsolated { waitingVersion = nil }
    }

    nonisolated func standardUserDriverWillFinishUpdateSession() {
        MainActor.assumeIsolated { waitingVersion = nil }
    }
}
