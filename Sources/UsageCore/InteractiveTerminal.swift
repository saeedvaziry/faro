import Foundation
import SwiftTerm

/// A short-lived TUI. A quiet screen is only a scheduling hint, not permission to press Return.
/// The one prompt Faro answers is a CLI asking, before anything was typed, whether to trust
/// Faro's own empty folder. Every other prompt stops the reading.
final class InteractiveTerminal: TerminalDelegate {
    private let pty: PTY
    private let finish: [String]?
    private lazy var terminal = Terminal(delegate: self, options: TerminalOptions(cols: 160, rows: 60, scrollback: 0))
    private var screen = ""
    /// The screen with the cursor's row cut at a visible cursor: what was typed, without a
    /// suggestion drawn after it, such as Copilot's grey completion of a half-typed command.
    private var typedScreen = ""
    private var cursorShown = true
    private var beforeInput = ""
    private var typedBeforeInput = ""
    private var changedAt: TimeInterval = 0
    private var closed = false
    private var failedWrite = false
    private var typed = false
    private var trust = Trust.none
    private enum Trust { case none, waiting, answering, answered }

    init(_ pty: PTY, finish: [String]?) {
        self.pty = pty
        self.finish = finish
    }

    func isProcessTrusted(source: Terminal) -> Bool { false }
    func showCursor(source: Terminal) { cursorShown = true }
    func hideCursor(source: Terminal) { cursorShown = false }
    func send(source: Terminal, data: ArraySlice<UInt8>) {
        do { try pty.write(data) } catch { failedWrite = true }
    }

    func perform(_ action: TerminalAction) throws -> Any? {
        switch action.op {
        case .slash:
            guard let command = action.value, Invocation.validCommand(command) else { throw UsageError.invalidStep }
            try wait(0.18, failure: "The CLI didn’t take control of terminal input.") { _ in true }
            try slash(command)
            return nil
        case .idle:
            let ms = action.milliseconds ?? 400
            guard (50...5000).contains(ms) else { throw UsageError.invalidStep }
            return try result(after: Double(ms) / 1000)
        default: throw UsageError.invalidStep
        }
    }

    // Existing Lua step lists share the same handshake. Individual key presses
    // still require an explicit guard and a redraw after every previous input.
    func run(_ steps: [Step]) throws -> String {
        var history = ""
        for (index, step) in steps.enumerated() {
            try wait(0.18, failure: "The CLI isn’t ready for input.") { _ in
                (step.when?.contains(where: self.screen.contains) ?? true) &&
                    (step.require.map(self.screen.contains) ?? true)
            }
            if let command = step.command {
                if index > 0 { history += screen + "\n" }
                try slash(command)
            } else if let key = step.bytes {
                try input(key)
            }
        }
        return try history + result(after: 0.4)
    }

    private func input(_ text: String) throws {
        guard !closed, pty.applicationControlsInput else { throw UsageError.connection }
        if trust != .answering { typed = true }
        beforeInput = screen
        typedBeforeInput = typedScreen
        try pty.write(Array(text.utf8)[...])
    }

    private func slash(_ command: String) throws {
        let initial = Set(Self.lines(typedScreen))
        let unavailable = "The CLI didn’t offer \(command) in its command menu."
        try input("/")
        var editor = ""
        var offered = false
        try wait(0.1, failure: unavailable) { _ in
            let rows = Self.lines(self.typedScreen).filter { !initial.contains($0) }
            let suggestions = Self.suggestions(in: rows)
            guard let prefix = Self.editorPrefix(in: rows), !suggestions.isEmpty else { return false }
            editor = prefix
            offered = suggestions.contains(command)
            return true
        }

        // Many CLIs show only the first few matches. Filter the list without
        // completing the command until the exact menu item has appeared.
        var typed = "/"
        if !offered {
            guard command.count > 2 else { throw UsageError(unavailable) }
            typed = String(command.dropLast())
            try input(String(typed.dropFirst()))
            try wait(0.1, failure: unavailable) { _ in
                let rows = Self.lines(self.typedScreen).filter { !initial.contains($0) }
                return rows.contains(editor + typed) && Self.suggestions(in: rows).contains(command)
            }
        }

        // A suggestion, a hint left over from startup, or kernel echo must not
        // count as the completed command in the editor we just identified.
        let completed = editor + command
        let prior = max(initial.contains(completed) ? 1 : 0, Self.lines(typedScreen).count { $0 == completed })
        try input(String(command.dropFirst(typed.count)))
        try wait(0.15, failure: "The CLI didn’t confirm the typed command. Nothing was submitted.") { _ in
            let rows = Self.lines(self.typedScreen)
            return !rows.contains(editor + typed) && rows.count { $0 == completed } > prior
        }
        try input("\r")
    }

    private static let border = CharacterSet.whitespaces.union(CharacterSet(charactersIn: "│┃▏▕█"))

    private static func lines(_ text: String) -> [String] {
        text.split(separator: "\n").map { $0.trimmingCharacters(in: border) }
    }

    // Learn the editor decoration from the response to '/', not a prompt glyph.
    private static func editorPrefix(in rows: [String]) -> String? {
        for row in rows where row.hasSuffix("/") {
            let prefix = row.dropLast()
            if !prefix.contains("/") && prefix.count <= 40 { return String(prefix) }
        }
        return nil
    }

    private static func suggestions(in rows: [String]) -> [String] {
        rows.compactMap { row in
            guard let match = row.prefixMatch(of: /^[^\p{L}\p{N}\/]*(\/[A-Za-z0-9][A-Za-z0-9_:-]*)(?:\s|$)/) else { return nil }
            return String(match.1)
        }
    }

    private func result(after delay: TimeInterval) throws -> String {
        try wait(delay, forInput: false, failure: "The CLI didn’t return a usage result.") { rows in
            guard let finish = self.finish else { return true }
            return rows.contains { row in finish.contains(where: row.contains) }
        }
        return screen
    }

    private func wait(_ delay: TimeInterval, forInput: Bool = true, failure: String, until matches: ([String]) -> Bool) throws {
        let previous = Set(Self.lines(beforeInput))
        while true {
            // Wake for bytes or when the last visible change has settled. Cursor
            // blinks and other invisible updates don't restart the idle timer.
            let remaining = delay - (pty.now - changedAt)
            let wait = remaining > 0 ? Int32(ceil(remaining * 1000)) : 150
            do {
                if !closed, let chunk = try pty.read(wait: wait) {
                    if !chunk.isEmpty { try render(chunk) }
                } else { closed = true }
            } catch let error as UsageError where error == .timeout { throw UsageError(failure) }
            if !screen.isEmpty, screen != beforeInput || typedScreen != typedBeforeInput, !terminal.synchronizedOutputActive,
               closed || (pty.now - changedAt >= delay && !pty.hasPendingOutput) {
                let fresh = Self.lines(screen).filter { !previous.contains($0) }
                let matched = matches(fresh)
                // A usage panel can report that the plan is rate limited. A fresh
                // completion marker means the usage request itself succeeded.
                if trust == .waiting { try answerTrust(); continue }
                if !forInput, finish != nil, matched { return }
                if fresh.contains(where: UsageError.isRateLimitFailure) { throw UsageError.rateLimited }
                if matched, !forInput || (!closed && pty.applicationControlsInput) { return }
            }
            if closed { throw UsageError(failure) }
        }
    }

    private func render(_ chunk: ArraySlice<UInt8>) throws {
        terminal.feed(buffer: chunk)
        guard !failedWrite else { throw UsageError.connection }
        let updated = String(decoding: terminal.getBufferAsData(), as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        var rows = (0..<terminal.rows).map { terminal.getLine(row: $0)?.translateToString(trimRight: true) ?? "" }
        let cursor = terminal.getCursorLocation()
        if cursorShown, rows.indices.contains(cursor.y), let line = terminal.getLine(row: cursor.y) {
            rows[cursor.y] = line.translateToString(endCol: cursor.x)
        }
        // Cells a CLI skipped over read as NUL. Claude's fullscreen TUI spaces its menu that way.
        let asTyped = rows.joined(separator: "\n").replacingOccurrences(of: "\0", with: " ")
        guard updated != screen || asTyped != typedScreen else { return }
        screen = updated
        typedScreen = asTyped
        changedAt = pty.now
        guard let stop = UsageError.promptBlocker(screen) else { return }
        guard stop == .folderPrompt else { throw stop }
        switch trust {
        case .none where !typed && Self.names(pty.directory, in: screen): trust = .waiting
        case .waiting, .answering: break
        default: throw stop
        }
    }

    // Choose the option that trusts the folder, remembering it where the CLI offers that, and
    // confirm only once the CLI shows it selected. Claude's default is "No, exit".
    private func answerTrust() throws {
        trust = .answering
        for _ in 0..<6 {
            let rows = Self.lines(screen)
            let options = rows.indices.filter { Self.choice(rows[$0]).prefixMatch(of: /^(yes|no)\b/) != nil }
            let yes = options.filter { Self.choice(rows[$0]).prefixMatch(of: /^yes\b/) != nil }
            guard let target = yes.first(where: { Self.choice(rows[$0]).contains("remember") })
                    ?? yes.first(where: { Self.choice(rows[$0]).contains("trust") }) ?? yes.first,
                  let selected = options.first(where: { rows[$0].hasPrefix("❯") || rows[$0].hasPrefix(">") })
            else { break }
            let up = selected > target
            let key = selected == target ? "\r" : "\u{1b}" + (terminal.applicationCursor ? "O" : "[") + (up ? "A" : "B")
            try input(key)
            try wait(0.15, failure: "The CLI didn’t respond to the folder prompt.") { _ in true }
            if selected == target {
                guard UsageError.promptBlocker(screen) != .folderPrompt else { break }
                trust = .answered
                return
            }
        }
        throw UsageError.folderPrompt
    }

    /// An option row without its selection marker or number, such as "yes, i trust this folder".
    private static func choice(_ row: String) -> String {
        row.drop { !$0.isLetter }.lowercased()
    }

    /// Whether the prompt names this folder. Ignore spacing, which wrapping and drawing change.
    private static func names(_ folder: String, in screen: String) -> Bool {
        let squeeze = { (text: String) in text.filter { !$0.isWhitespace } }
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let names = [folder, URL(fileURLWithPath: folder).resolvingSymlinksInPath().path]
            + (folder.hasPrefix(home + "/") ? ["~" + folder.dropFirst(home.count)] : [])
        return names.map(squeeze).contains(where: squeeze(screen).contains)
    }
}
