import AppKit
import UsageCore

/// Helps people make their own providers: an agent skill in the providers folder, ways to start an
/// agent there, and `Faro check` / `Faro parse` for testing a script without the menu.
@MainActor enum ProviderKit {
    static let skillName = "faro-provider"
    /// Where coding agents look for skills in the folder they start in.
    private static let skillFolders = [".claude/skills", ".agents/skills"]

    /// Writes the skill into the folder, with this copy of Faro's path in it.
    static func install(in folder: URL) {
        guard let template = Bundle.app.url(forResource: "SKILL", withExtension: "md", subdirectory: "Skill")
            .flatMap({ try? String(contentsOf: $0, encoding: .utf8) }) else { return }
        let text = template.replacingOccurrences(of: "{{FARO}}", with: Bundle.main.executablePath ?? "Faro")
            .replacingOccurrences(of: "{{FOLDER}}", with: folder.path)
        for parent in skillFolders {
            // The skill was called bar-provider while the app was called Bar.
            try? FileManager.default.removeItem(at: folder.appending(path: "\(parent)/bar-provider"))
            let directory = folder.appending(path: "\(parent)/\(skillName)")
            let file = directory.appending(path: "SKILL.md")
            guard (try? String(contentsOf: file, encoding: .utf8)) != text else { continue }
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try? text.write(to: file, atomically: true, encoding: .utf8)
        }
    }

    static func prompt(for tool: String) -> String {
        let tool = tool.trimmingCharacters(in: .whitespacesAndNewlines)
        let target = tool.isEmpty ? "a CLI I use (ask me which one)" : tool
        return "Use the \(skillName) skill to make a Faro provider for \(target). Test it with Faro's check command before you finish."
    }

    struct Agent: Identifiable {
        let name, cli: String
        var id: String { cli }
        /// The command that starts the agent with a first message.
        let command: (_ executable: String, _ prompt: String) -> [String]
    }

    static let agents = [
        Agent(name: "Claude Code", cli: "claude") { [$0, $1] },
        Agent(name: "Codex", cli: "codex") { [$0, $1] },
    ]

    /// Opens Terminal in the folder and starts the agent there with the prompt.
    static func start(_ agent: Agent, executable: String, prompt: String, in folder: URL) {
        let words = agent.command(executable, prompt)
        let script = "#!/bin/zsh\ncd \(quote(folder.path)) || exit 1\nclear\nexec \(words.map(quote).joined(separator: " "))\n"
        let file = FileManager.default.temporaryDirectory.appending(path: "Faro \(agent.name).command")
        do {
            try script.write(to: file, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: file.path)
            openInTerminal(file)
        } catch { NSLog("Could not start \(agent.name): \(error)") }
    }

    static func openInTerminal(_ url: URL) {
        let terminal = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Terminal")
            ?? URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app")
        NSWorkspace.shared.open([url], withApplicationAt: terminal, configuration: NSWorkspace.OpenConfiguration())
    }

    static func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    private static func quote(_ word: String) -> String {
        "'" + word.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}

/// `Faro check <file.lua>` and `Faro parse <file.lua> [output]`: what an agent runs to test a
/// provider. Returns nil when the app should start as usual.
enum ProviderCommand {
    static let usage = """
        Usage: Faro check <provider.lua>            run the provider against its CLI
               Faro parse <provider.lua> [output]   parse saved CLI output (or standard input)
        """

    static func run(_ arguments: [String]) -> Int32? {
        guard arguments.count >= 2, ["check", "parse", "help", "--help"].contains(arguments[1]) else { return nil }
        let command = arguments[1]
        guard (command == "check" && arguments.count == 3) || (command == "parse" && (3...4).contains(arguments.count)) else {
            FileHandle.standardError.write(Data((usage + "\n").utf8))
            return command.hasSuffix("help") ? 0 : 2
        }
        do {
            let file = URL(fileURLWithPath: arguments[2])
            let provider = try Provider(source: String(contentsOf: file, encoding: .utf8), scriptURL: file)
            let result: Usage
            if command == "parse" {
                let data = arguments.count == 4 ? try Data(contentsOf: URL(fileURLWithPath: arguments[3]))
                    : FileHandle.standardInput.readDataToEndOfFile()
                result = try provider.parse(String(decoding: data, as: UTF8.self))
            } else {
                let client = TerminalClient(directory: AppInfo.terminalDirectory())
                guard client.executable(for: provider) != nil else { throw UsageError("\(provider.cli) not found on PATH.") }
                result = try wait { try await client.fetch(provider) }
            }
            print(json(describe(provider, result)))
            return 0
        } catch {
            print(json(["error": error.localizedDescription]))
            return 1
        }
    }

    private static func describe(_ p: Provider, _ usage: Usage) -> [String: Any] {
        var out: [String: Any] = ["id": p.id, "name": p.name, "command": p.command]
        out["limits"] = usage.limits.map { limit -> [String: Any] in
            var item: [String: Any] = ["id": limit.id, "label": limit.label, "used": limit.used]
            if let reset = limit.reset { item["reset"] = reset }
            if let date = limit.resetDate { item["resetDate"] = ISO8601DateFormatter().string(from: date) }
            else { item["resetDate"] = NSNull() }
            if let length = limit.length { item["window"] = length }
            return item
        }
        if let resets = usage.resets { out["resets"] = resets }
        if let detail = usage.resetDetail { out["resetDetail"] = detail }
        return out
    }

    private static func json(_ object: [String: Any]) -> String {
        let data = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        return data.map { String(decoding: $0, as: UTF8.self) } ?? "{}"
    }

    private static func wait<T: Sendable>(_ work: @escaping @Sendable () async throws -> T) throws -> T {
        nonisolated(unsafe) var result: Result<T, Error>?
        let done = DispatchSemaphore(value: 0)
        Task.detached {
            do { result = .success(try await work()) } catch { result = .failure(error) }
            done.signal()
        }
        done.wait()
        return try result!.get()
    }
}
