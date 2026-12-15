import CryptoKit
import Foundation
import Lua
import Native

public struct Provider: Identifiable, Sendable {
    private struct Descriptor: Decodable, Sendable {
        let id, name, icon, cli: String
        let read: Invocation
        let canReset: Bool
    }

    private let descriptor: Descriptor
    private let source: String
    public let scriptURL: URL?
    public let fingerprint: String
    public var id: String { descriptor.id }
    public var name: String { descriptor.name }
    public var icon: String { descriptor.icon }
    public var cli: String { descriptor.cli }
    public var canReset: Bool { descriptor.canReset }
    var read: Invocation { descriptor.read }
    public var command: String {
        let launch = ([cli] + (read.args ?? [])).joined(separator: " ")
        if read.mode == .interactive { return launch + " (interactive)" }
        return ([launch] + (read.steps ?? []).compactMap(\.command)).joined(separator: " → ")
    }

    public init(source: String, scriptURL: URL? = nil) throws {
        let d: Descriptor = try Self.evaluate(source, stage: "describe")
        guard d.id.range(of: #"^[a-z0-9][a-z0-9_-]{0,47}$"#, options: .regularExpression) != nil,
              d.cli.range(of: #"^[A-Za-z0-9][A-Za-z0-9_.+-]{0,79}$"#, options: .regularExpression) != nil,
              (1...48).contains(d.name.count), !d.name.contains(where: \.isNewline),
              (1...80).contains(d.icon.count), !d.icon.contains("/")
        else { throw UsageError("Check id, name, icon and cli.") }
        _ = try d.read.validated()
        descriptor = d
        self.source = source
        self.scriptURL = scriptURL
        fingerprint = Catalog.fingerprint(source)
    }

    public func parse(_ output: String) throws -> Usage {
        let result: Usage = try Self.evaluate(source, stage: "parse", text: output)
        return try result.validated()
    }

    typealias Interaction = (TerminalAction) throws -> Any?

    func fetch(interact: @escaping Interaction) throws -> Usage {
        let usage: Usage = try Self.evaluate(source, stage: "fetch", interact: interact)
        return try usage.validated()
    }

    func redeem(_ invocation: Invocation, interact: @escaping Interaction) throws {
        let outcome: String = try Self.evaluate(source, stage: "redeem", text: UUID().uuidString, interact: interact)
        guard invocation.finish?.contains(outcome) == true else { throw UsageError.unconfirmed }
    }

    func resetCommand() throws -> Invocation {
        guard canReset else { throw UsageError("This CLI does not offer resets.") }
        let invocation: Invocation = try Self.evaluate(source, stage: "reset")
        guard let finish = invocation.finish, !finish.isEmpty, finish.allSatisfy({ !$0.isEmpty })
        else { throw UsageError("A reset needs an explicit success message.") }
        return try invocation.validated()
    }

    private static let contract = Bundle.usageCore.url(forResource: "contract", withExtension: "lua")

    private static func evaluate<T: Decodable>(_ source: String, stage: String, text: String = "",
                                               interact: Interaction? = nil) throws -> T {
        guard let contract else { throw UsageError("Missing Lua contract.") }
        let root = LuaState(libraries: .safe)
        defer { root.close() }
        let state = interact == nil ? root : root.newthread()
        try state.load(file: contract.path)
        try state.load(string: source, name: "provider")
        state.push(stage)
        state.push(text)
        if let begin = text.firstIndex(of: "{"), let end = text.lastIndex(of: "}"), begin < end,
           let json = try? JSONSerialization.jsonObject(with: Data(text[begin...end].utf8)) {
            try pushJSON(json, onto: state)
        } else {
            state.pushnil()
        }
        if let interact {
            try drive(state, interact: interact)
        } else if run_provider(state, 4) != 0 {
            // Errors during parsing can contain terminal output. Never surface it.
            throw UsageError(stage == "describe" ? "Invalid Lua provider." : "Could not parse the CLI response.")
        }
        guard let result: T = state.todecodable(-1) else {
            throw UsageError("The provider returned an invalid \(stage) table.")
        }
        return result
    }

    // Run IO outside the protected Lua call, never across a Lua longjmp.
    private static func drive(_ state: LuaState, interact: Interaction) throws {
        var arguments: Int32 = 4, results: Int32 = 0
        for index in 0...12 {
            switch resume_provider(state, arguments, &results) {
            case 0 where results == 1: return
            case 1 where results == 1 && index < 12: // LUA_YIELD
                guard let action: TerminalAction = state.todecodable(-1) else { throw UsageError.invalidStep }
                state.pop()
                if let reply = try interact(action) {
                    try pushJSON(reply, onto: state)
                } else { state.pushnil() }
                arguments = 1
            default: throw UsageError("Could not complete the CLI interaction.")
            }
        }
    }

    // Preserve JSON booleans and nulls instead of bridging them as numbers or userdata.
    private static func pushJSON(_ value: Any, onto state: LuaState, depth: Int = 0) throws {
        guard depth < 24 else { throw UsageError("CLI response too deeply nested.") }
        state.checkstack(4)
        switch value {
        case let values as [String: Any]:
            state.newtable()
            for (key, item) in values {
                state.push(key)
                try pushJSON(item, onto: state, depth: depth + 1)
                state.rawset(-3)
            }
        case let values as [Any]:
            state.newtable()
            for (index, item) in values.enumerated() {
                state.push(index + 1)
                try pushJSON(item, onto: state, depth: depth + 1)
                state.rawset(-3)
            }
        case let n as NSNumber where CFGetTypeID(n) == CFBooleanGetTypeID(): state.push(n.boolValue)
        case is NSNull: state.pushnil()
        default: state.push(any: value)
        }
    }
}

public struct Catalog: Sendable {
    public private(set) var providers: [Provider] = []
    public private(set) var issues: [String] = []
    /// Built-in providers whose script is no longer in the folder.
    public private(set) var missing: [String] = []
    public static let builtins = ["claude", "codex", "grok", "antigravity", "opencode", "copilot"]

    static let bundled = Bundle.usageCore.resourceURL!.appending(path: "Providers")
    /// The shipped source of each built-in provider.
    static let shipped: [String: String] = Dictionary(uniqueKeysWithValues: builtins.compactMap { id in
        (try? String(contentsOf: bundled.appending(path: id + ".lua"), encoding: .utf8)).map { (id, $0) }
    })
    /// What the folder's manifest is called. The loader skips hidden files.
    static let manifestName = ".builtins.json"

    /// Without a directory, the shipped providers. With one, every script in it, after copying in
    /// the built-in providers it hasn't had yet.
    public init(directory: URL? = nil) {
        guard let directory else {
            for id in Self.builtins { load(Self.bundled.appending(path: id + ".lua"), keepURL: false) }
            return
        }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            Self.install(into: directory)
            let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil,
                                                                     options: .skipsHiddenFiles)
            for file in files.sorted(by: { $0.path < $1.path }) where file.pathExtension == "lua" {
                load(file, keepURL: true)
            }
        } catch { issues.append("Could not open the providers folder.") }
        missing = Self.builtins.filter { id in !providers.contains { $0.id == id } }
    }

    /// Copies each built-in provider into the folder the first time it is seen, and replaces a copy
    /// the user never changed when the app ships a new version. A built-in the user deleted stays
    /// deleted, and an edited one is theirs.
    static func install(into directory: URL) {
        var manifest = readManifest(directory)
        for (id, source) in shipped {
            let file = directory.appending(path: id + ".lua")
            let current = try? String(contentsOf: file, encoding: .utf8)
            let fresh = fingerprint(source)
            switch manifest[id] {
            case nil where current == nil:
                if (try? source.write(to: file, atomically: true, encoding: .utf8)) != nil { manifest[id] = fresh }
            case nil:
                manifest[id] = "" // The user's own file under that name: never replace it.
            case let installed? where current.map(fingerprint) == installed && installed != fresh:
                if (try? source.write(to: file, atomically: true, encoding: .utf8)) != nil { manifest[id] = fresh }
            default: break
            }
        }
        writeManifest(manifest, directory)
    }

    /// Puts the shipped script of each missing built-in provider back into the folder.
    public static func restore(_ ids: [String], into directory: URL) throws {
        var manifest = readManifest(directory)
        for id in ids {
            guard let source = shipped[id] else { continue }
            let file = directory.appending(path: id + ".lua")
            guard !FileManager.default.fileExists(atPath: file.path) else { continue }
            try source.write(to: file, atomically: true, encoding: .utf8)
            manifest[id] = fingerprint(source)
        }
        writeManifest(manifest, directory)
    }

    /// Whether this is a built-in provider exactly as shipped, which needs no review.
    public static func isShipped(_ provider: Provider) -> Bool {
        shipped[provider.id].map(fingerprint) == provider.fingerprint
    }

    static func fingerprint(_ source: String) -> String {
        Data(SHA256.hash(data: Data(source.utf8))).base64EncodedString()
    }

    private static func readManifest(_ directory: URL) -> [String: String] {
        guard let data = try? Data(contentsOf: directory.appending(path: manifestName)),
              let manifest = try? JSONDecoder().decode([String: String].self, from: data) else { return [:] }
        return manifest
    }

    private static func writeManifest(_ manifest: [String: String], _ directory: URL) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try? encoder.encode(manifest).write(to: directory.appending(path: manifestName), options: .atomic)
    }

    private mutating func load(_ file: URL, keepURL: Bool) {
        do {
            let info = try file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
            guard info.isRegularFile == true, info.isSymbolicLink != true, (info.fileSize ?? 0) <= 65536
            else { throw UsageError("Expected a Lua file up to 64 KB.") }
            let provider = try Provider(source: String(contentsOf: file, encoding: .utf8), scriptURL: keepURL ? file : nil)
            guard !providers.contains(where: { $0.id == provider.id }) else { throw UsageError("Duplicate provider ID.") }
            providers.append(provider)
        } catch { issues.append("\(file.lastPathComponent): \(error.localizedDescription)") }
    }
}
