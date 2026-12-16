// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "AIUsage",
    platforms: [.macOS(.v26)],
    products: [.executable(name: "Faro", targets: ["AIUsage"])],
    dependencies: [
        .package(url: "https://github.com/migueldeicaza/SwiftTerm.git", exact: "1.99.6"),
        // Swift 6.4 C function pointer fix, not in 1.0.0.
        .package(url: "https://github.com/tomsci/LuaSwift.git", revision: "985e19af1ae62639e54e4ce2a9f7712a29b5432c"),
        // App updates. Scripts/build.sh copies the framework into the app.
        .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.10.0"),
    ],
    targets: [
        .target(name: "Native", dependencies: [.product(name: "Lua", package: "LuaSwift")]),
        .target(name: "UsageCore", dependencies: [
            "Native", "SwiftTerm", .product(name: "Lua", package: "LuaSwift"),
        ], resources: [.copy("Providers"), .copy("contract.lua")]),
        .executableTarget(name: "AIUsage", dependencies: [
            "UsageCore", .product(name: "Sparkle", package: "Sparkle"),
        ], resources: [.copy("Icons"), .copy("Skill")]),
        .testTarget(name: "UsageCoreTests", dependencies: ["UsageCore"]),
    ]
)
