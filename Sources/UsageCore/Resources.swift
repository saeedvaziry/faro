import Foundation

extension Bundle {
    /// This module's resources. SwiftPM's `Bundle.module` looks for them at the top of the app,
    /// where a signed app can't keep them, and otherwise in the build folder, which only exists on the
    /// Mac that built it. Scripts/build.sh puts them in Contents/Resources.
    static let usageCore: Bundle = {
        if let url = Bundle.main.resourceURL?.appending(path: "AIUsage_UsageCore.bundle"), let bundle = Bundle(url: url) {
            return bundle
        }
        return .module
    }()
}
