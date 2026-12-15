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

    init(source: String, scriptURL: URL? = nil) throws {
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
        fingerprint = Data(SHA256.hash(data: Data(source.utf8))).base64EncodedString()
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

    private static let contract = Bundle.module.url(forResource: "contract", withExtension: "lua")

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
    public static let builtins = ["claude", "codex", "grok", "antigravity", "opencode", "copilot"]

    public init(directory: URL? = nil) {
        let bundled = Bundle.module.resourceURL!.appending(path: "Providers")
        for id in Self.builtins { load(bundled.appending(path: id + ".lua"), builtin: true) }
        guard let directory else { return }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil,
                                                                     options: .skipsHiddenFiles)
            for file in files.sorted(by: { $0.path < $1.path }) where file.pathExtension == "lua" {
                load(file, builtin: false)
            }
        } catch { issues.append("Could not open the providers folder.") }
    }

    private mutating func load(_ file: URL, builtin: Bool) {
        do {
            let info = try file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
            guard info.isRegularFile == true, info.isSymbolicLink != true, (info.fileSize ?? 0) <= 65536
            else { throw UsageError("Expected a Lua file up to 64 KB.") }
            let provider = try Provider(source: String(contentsOf: file, encoding: .utf8), scriptURL: builtin ? nil : file)
            guard !providers.contains(where: { $0.id == provider.id }) else { throw UsageError("Duplicate provider ID.") }
            providers.append(provider)
        } catch { issues.append("\(file.lastPathComponent): \(error.localizedDescription)") }
    }
}
