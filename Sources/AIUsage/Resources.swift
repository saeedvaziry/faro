import Foundation

extension Bundle {
    /// The app's resources: Contents/Resources in the built app, the build folder under `swift run`.
    /// See Bundle.usageCore in UsageCore for why not `Bundle.module`.
    static let app: Bundle = {
        if let url = Bundle.main.resourceURL?.appending(path: "AIUsage_AIUsage.bundle"), let bundle = Bundle(url: url) {
            return bundle
        }
        return .module
    }()
}
