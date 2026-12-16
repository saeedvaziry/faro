import Darwin
import Foundation
import Native

public struct TerminalClient: Sendable {
    public let directory: URL
    private let path: String
    private let timeout: TimeInterval
    // No overlapping TUIs or blocking IO on the main or cooperative executors.
    private static let queue = DispatchQueue(label: "ai-usage.terminal", qos: .utility)

    public init(directory: URL, path: String? = nil, timeout: TimeInterval = 15) {
        self.directory = directory
        self.timeout = timeout
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let nvm = "\(home)/.nvm/versions/node"
        let versions = (try? FileManager.default.contentsOfDirectory(atPath: nvm)) ?? []
        let nodeBins = versions.filter { $0.hasPrefix("v") }
            .sorted { $0.localizedStandardCompare($1) == .orderedDescending }.map { "\(nvm)/\($0)/bin" }
        let defaults = ["\(home)/.local/bin", "\(home)/.opencode/bin", "\(home)/.bun/bin", "\(home)/.npm-global/bin",
                        "\(home)/.volta/bin", "\(home)/.grok/bin", "\(home)/Library/pnpm", "\(home)/.local/share/mise/shims",
                        "/opt/homebrew/bin", "/usr/local/bin", "/Applications/Codex.app/Contents/Resources",
                        "/usr/bin", "/bin", "/usr/sbin", "/sbin"] + nodeBins
        let inherited = ProcessInfo.processInfo.environment["PATH"]?.split(separator: ":").map(String.init) ?? []
        self.path = path ?? (inherited + defaults).filter { $0.hasPrefix("/") }.joined(separator: ":")
    }

    public func executable(for provider: Provider) -> String? { launcher(for: provider)?.first }

    /// The program and leading arguments that start a provider's CLI. Copilot set up only through
    /// `gh copilot` starts through gh, which signs it in. Its downloaded copy alone isn't signed in.
    func launcher(for provider: Provider) -> [String]? {
        if let file = executable(named: provider.cli) { return [file] }
        let downloaded = FileManager.default.homeDirectoryForCurrentUser.path + "/.local/share/gh/copilot/copilot"
        if provider.cli == "copilot", let gh = executable(named: "gh"),
           FileManager.default.isExecutableFile(atPath: downloaded) { return [gh, "copilot", "--"] }
        return nil
    }

    public func executable(named cli: String) -> String? {
        for dir in path.split(separator: ":") {
            let file = String(dir) + "/" + cli
            if FileManager.default.isExecutableFile(atPath: file) { return file }
        }
        return nil
    }

    public func fetch(_ provider: Provider) async throws -> Usage {
        try await perform {
            let invocation = provider.read
            return try withTerminal(provider, invocation) { pty in
                switch invocation.mode {
                case .interactive:
                    let terminal = InteractiveTerminal(pty, finish: invocation.finish)
                    return try provider.fetch(interact: terminal.perform)
                case .rpc:
                    let client = try LineRPC(pty)
                    return try provider.fetch(interact: client.perform)
                case nil:
                    return try provider.parse(pty.capture(invocation))
                }
            }
        }
    }

    public func reset(_ provider: Provider, usage: Usage) async throws {
        guard (usage.resets ?? 0) > 0 else { throw UsageError.noCredit }
        try await perform {
            let invocation = try provider.resetCommand()
            try withTerminal(provider, invocation) { pty in
                do {
                    if invocation.mode == .rpc {
                        let client = try LineRPC(pty)
                        try provider.redeem(invocation, interact: client.perform)
                    } else {
                        _ = try pty.capture(invocation)
                    }
                } catch let issue as UsageError where [UsageError.noCredit, .nothingToReset, .signIn, .unsupported, .folderPrompt].contains(issue) {
                    throw issue
                } catch {
                    // A lost response is not evidence that the credit wasn't spent.
                    throw UsageError.unconfirmed
                }
            }
        }
    }

    private func perform<T: Sendable>(_ work: @escaping @Sendable () throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            Self.queue.async { continuation.resume(with: Result { try work() }) }
        }
    }

    private func withTerminal<T>(_ provider: Provider, _ invocation: Invocation, _ body: (PTY) throws -> T) throws -> T {
        guard let launcher = launcher(for: provider) else { throw UsageError("\(provider.cli) not found") }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let args = launcher + (invocation.args ?? [])
        let env = ["HOME=\(FileManager.default.homeDirectoryForCurrentUser.path)", "PATH=\(path)",
                   "USER=\(NSUserName())", "LOGNAME=\(NSUserName())", "LANG=en_US.UTF-8", "BROWSER=/usr/bin/false",
                   "TMPDIR=\(NSTemporaryDirectory())", "TERM=xterm-256color", "COLORTERM=truecolor",
                   "DISABLE_AUTOUPDATER=1", "CLAUDE_CODE_SKIP_PROMPT_HISTORY=1"]
        let argv = args.map { strdup($0) } + [nil]
        let envp = env.map { strdup($0) } + [nil]
        defer { (argv + envp).forEach { free($0) } }
        var master: Int32 = -1
        let pid = start_pty(&master, directory.path, argv, envp, 60, 160)
        guard pid > 0 else { throw UsageError("Could not start a terminal.") }
        defer { stop_pty(pid, master) }
        return try body(PTY(fd: master, timeout: timeout, directory: directory.path))
    }
}

// One deadline and output budget for the entire invocation, including all Lua steps.
final class PTY {
    private let fd: Int32
    private let deadline: TimeInterval
    /// The folder the CLI runs in: Faro's own, the only one Faro tells a CLI to trust.
    let directory: String
    private var bytes = [UInt8](repeating: 0, count: 16384)
    private var remaining = 1024 * 1024
    var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    init(fd: Int32, timeout: TimeInterval, directory: String) {
        self.fd = fd
        self.directory = directory
        deadline = ProcessInfo.processInfo.systemUptime + timeout
    }

    // Observe the CLI's settings. Never force a TUI into raw mode to pass this check.
    var applicationControlsInput: Bool {
        var flags = termios()
        return tcgetattr(fd, &flags) == 0 && flags.c_lflag & tcflag_t(ICANON | ECHO) == 0
    }

    var hasPendingOutput: Bool {
        var descriptor = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
        return poll(&descriptor, 1, 0) != 0
    }

    func configureLineProtocol() throws {
        var flags = termios()
        guard tcgetattr(fd, &flags) == 0 else { throw UsageError.connection }
        cfmakeraw(&flags)
        guard tcsetattr(fd, TCSANOW, &flags) == 0 else { throw UsageError.connection }
    }

    func write(_ data: ArraySlice<UInt8>) throws {
        guard now < deadline else { throw UsageError.timeout }
        let written = data.withUnsafeBytes { Darwin.write(fd, $0.baseAddress, $0.count) }
        guard written == data.count else { throw UsageError.connection }
    }

    // nil means EOF. An empty slice means no bytes arrived during this poll.
    func read(wait: Int32 = 200) throws -> ArraySlice<UInt8>? {
        var pollFD = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
        while now < deadline {
            let interval = min(Double(wait), max(1, ceil((deadline - now) * 1000)))
            let ready = poll(&pollFD, 1, Int32(interval))
            if ready < 0 && errno == EINTR { continue }
            guard ready >= 0 else { throw UsageError.connection }
            if ready == 0 { return [] }
            let size = Darwin.read(fd, &bytes, bytes.count)
            if size < 0 && (errno == EAGAIN || errno == EINTR) { continue }
            if size == 0 || (size < 0 && errno == EIO) { return nil }
            guard size > 0 else { throw UsageError.connection }
            remaining -= size
            guard remaining >= 0 else { throw UsageError("CLI output exceeded 1 MB.") }
            return bytes[..<size]
        }
        throw UsageError.timeout
    }

    func capture(_ invocation: Invocation) throws -> String {
        if let steps = invocation.steps, !steps.isEmpty {
            return try InteractiveTerminal(self, finish: invocation.finish).run(steps)
        }
        // Don't wrap machine-readable output at the terminal's column boundary.
        var raw = Data()
        while let chunk = try read() { raw.append(contentsOf: chunk) }
        let text = String(decoding: raw, as: UTF8.self).replacingOccurrences(of: "\r\n", with: "\n")
        if let error = UsageError.blocker(text) { throw error }
        if let finish = invocation.finish, !finish.contains(where: text.contains) { throw UsageError.unconfirmed }
        return text
    }
}
