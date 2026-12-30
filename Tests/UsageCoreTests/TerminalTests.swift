import Foundation
import Testing
@testable import UsageCore

private func fixture(_ script: String, name: String = "fixture", timeout: TimeInterval = 2.5,
                     _ test: (TerminalClient) async throws -> Void) async throws {
    let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    let executable = dir.appending(path: name)
    try ("#!/bin/sh\nset -eu\n[ -t 0 ] && [ -t 1 ] && [ -t 2 ] || exit 1\n" + script)
        .write(to: executable, atomically: true, encoding: .utf8)
    try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: executable.path)
    try await test(TerminalClient(directory: dir, path: dir.path + ":/usr/bin:/bin", timeout: timeout))
}

private func builtin(_ id: String) throws -> Provider {
    try #require(Catalog().providers.first { $0.id == id })
}

@Test(arguments: Catalog.builtins) func offlineCLIs(id: String) async throws {
    let expected = ["claude": [34, 58], "grok": [24], "copilot": [46, 19, 39],
                    "antigravity": [13, 44], "opencode": [61, 85, 48], "codex": [72, 41]]
    let provider = try builtin(id)
    let script = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "Fixtures/cli.sh")
    try await fixture(String(contentsOf: script, encoding: .utf8), name: provider.cli) { client in
        let result = try await client.fetch(provider)
        #expect(result.limits.map { $0.percent(remaining: false) } == expected[id])
        if id == "codex" { #expect(result.resets == 2) }
    }
}

private let raw = #"""
    stty raw -echo
    expect() {
      expected=$(printf '%b' "$1")
      received=$(dd bs=1 count="${#expected}" 2>/dev/null)
      [ "$received" = "$expected" ] || exit 1
    }

    """#

private let menu = raw + #"""
    printf '\033[32mReady\033[0m\r\n'
    expect '/'
    printf '◇ /\r\n  \033[34m/usage\033[0m    Show plan'
    expect usage

    """#

private let submittedUsage = menu + #"""
    printf '\033[2J\033[H◇ /usage'
    expect '\r'

    """#

@Test func claudePlanWarningDoesNotHideUsage() async throws {
    let claude = try builtin("claude")
    try await fixture(submittedUsage + #"""
        printf '\033[2J\033[HRate limited'
        sleep 0.1
        printf '\r\nCurrent session\r\n100%% used\r\nCurrent week (all models)\r\n48%% used'
        printf '\r\nKeep working when rate limited'
        """#, name: "claude") { client in
        let usage = try await client.fetch(claude)
        #expect(usage.limits.map(\.used) == [100, 48])
    }
}

@Test func claudeMenuHintIsNotAnError() async throws {
    let claude = try builtin("claude")
    let script = submittedUsage.replacingOccurrences(of: "Show plan", with: "Check usage when rate limited")
    try await fixture(script + #"""
        printf '\033[2J\033[HCurrent session\r\n21%% used'
        """#, name: "claude") { client in
        let usage = try await client.fetch(claude)
        #expect(usage.limits.first?.used == 21)
    }
}

@Test func claudeUsageRequestCanStillBeThrottled() async throws {
    let claude = try builtin("claude")
    try await fixture(submittedUsage + #"""
        printf '\033[2J\033[HError fetching usage data: 429 Too Many Requests'
        """#, name: "claude") { client in
        await #expect(throws: UsageError.rateLimited) { try await client.fetch(claude) }
    }
}

@Test func usesTerminalAndRendersRedraws() async throws {
    let provider = try Provider(source: """
        return {id="test",name="Test",icon="star",cli="fixture",
          read={steps={{when={"Ready"},command="/usage"}},finish={"% used"}},
          five_hour=function(t) return meter(t) end}
        """)
    try await fixture(submittedUsage + #"""
        printf '\033[2J\033[H99%% used'
        sleep 0.28
        printf '\r\033[K\033[1m32%% used\033[0m'
        sleep 3
        """#) { client in
        let result = try await client.fetch(provider)
        #expect(result.limits.first?.used == 32)
    }
}

@Test func luaCanReadScreenAndChooseNextCommand() async throws {
    let provider = try Provider(source: """
        return {id="test",name="Test",icon="star",cli="fixture",
          usage=function(t)
            t:slash("usage")
            t:waitForIdle(100)
            if t:screen():find("See details") then t:slash("details") end
            return t:screen()
          end,
          weekly=function(t) return meter(t) end}
        """)
    try await fixture(submittedUsage + #"""
        printf '\033[2J\033[HSee details'
        expect '/'
        printf '\033[2J\033[H/\r\n  /details   Plan usage'
        expect details
        printf '\033[2J\033[H/details'
        expect '\r'
        printf '\033[2J\033[H15%% used'
        """#) { client in
        let result = try await client.fetch(provider)
        #expect(result.limits.first?.used == 15)
    }
}

@Test func keepsOneOutputBudgetAcrossPrompts() async throws {
    let claude = try builtin("claude")
    try await fixture(submittedUsage + #"""
        dd if=/dev/zero bs=16384 count=64 2>/dev/null | tr '\000' '\015'
        printf 'Current session 20%% used'
        """#, name: "claude", timeout: 5) { client in
        await #expect(throws: UsageError("CLI output exceeded 1 MB.")) { try await client.fetch(claude) }
    }
}

@Test func explicitResetAndGuard() async throws {
    let provider = try Provider(source: """
        return {id="test",name="Test",icon="star",cli="fixture",read={args={"usage"}},
          weekly=function(t,j) return j.used end, resets=function(t,j) return j.resets end,
          reset=function() return {args={"reset"},finish={"Reset complete"}} end}
        """)
    try await fixture(#"""
        case "$1" in
          usage) printf '{"used":53,"resets":1}\n' ;;
          reset) printf 'Reset complete\n' ;;
        esac
        """#) { client in
        let result = try await client.fetch(provider)
        #expect(result.limits.first?.used == 53)
        try await client.reset(provider, usage: result)
        let zero = try provider.parse(#"{"used":0,"resets":0}"#)
        await #expect(throws: UsageError.self) { try await client.reset(provider, usage: zero) }
    }
}

@Test func neverAcceptsTrustPromptForAnotherFolder() async throws {
    let claude = try builtin("claude")
    let prompt = "printf 'Accessing workspace:\\r\\n/tmp/elsewhere\\r\\nDo you trust this folder?\\r\\n❯ No, exit\\r\\n  Yes, I trust this folder'"
    try await fixture(raw + prompt + "\ndd bs=1 count=1 of=unexpected 2>/dev/null", name: "claude") { client in
        await #expect(throws: UsageError.folderPrompt) { try await client.fetch(claude) }
        #expect((try? Data(contentsOf: client.directory.appending(path: "unexpected")).isEmpty) != false)
    }
}

// Screens as Claude Code and Copilot draw them on first run in a new folder.
@Test(arguments: ["claude", "copilot"]) func trustsFaroFolderOnFirstRun(id: String) async throws {
    let provider = try builtin(id)
    let prompt = id == "claude" ? #"""
        printf 'Accessing workspace:\r\n%s\r\nQuick safety check: Is this a project you created or one you trust?\r\n' "$PWD"
        printf '❯ No, exit\r\n  Yes, I trust this folder\r\nEnter to confirm'
        expect '\033[B'
        printf '\033[2J\033[HAccessing workspace:\r\n%s\r\n  No, exit\r\n❯ Yes, I trust this folder' "$PWD"
        expect '\r'
        touch trusted

        """# : #"""
        printf '│ Confirm folder trust\r\n│ %s\r\n│ Do you trust the files in this folder?\r\n' "$PWD"
        printf '│ ❯ 1. Yes\r\n│   2. Yes, and remember this folder for future sessions\r\n│   3. No (Esc)'
        expect '\033[B'
        printf '\033[2J\033[H│ %s\r\n│ Do you trust the files in this folder?\r\n' "$PWD"
        printf '│   1. Yes\r\n│ ❯ 2. Yes, and remember this folder for future sessions\r\n│   3. No (Esc)'
        expect '\r'
        touch trusted

        """#
    try await fixture(raw + prompt + #"""
        printf '\033[2J\033[HReady\r\n'
        expect '/'
        printf '◇ /\r\n  /usage    Show plan'
        expect usage
        printf '\033[2J\033[H◇ /usage'
        expect '\r'
        printf '\033[2J\033[HCurrent session\r\n███ 34%% used\r\nSession  ███░░ 34%% used\r\n'
        sleep 1
        """#, name: provider.cli) { client in
        let result = try await client.fetch(provider)
        #expect(result.limits.first?.percent(remaining: false) == 34)
        #expect(FileManager.default.fileExists(atPath: client.directory.appending(path: "trusted").path))
    }
}

// Copilot draws the rest of the first matching command after the cursor, in grey. Only the text
// before a visible cursor is typed, so the last key can move the cursor without changing the text.
@Test func suggestionAfterCursorIsNotTyped() async throws {
    let claude = try builtin("claude")
    try await fixture(raw + #"""
        printf 'Ready\r\n> '
        expect '/'
        printf '\033[2J\033[H  /add-dir   Add a folder\r\n  /agents   Agents\r\n> /add-dir\033[7D'
        expect usag
        printf '\033[2J\033[H  /usage   Plan usage\r\n> /usage\033[1D'
        expect e
        printf '\033[1C'
        expect '\r'
        printf '\033[2J\033[HCurrent session\r\n███ 34%% used\r\n'
        sleep 1
        """#, name: "claude") { client in
        let result = try await client.fetch(claude)
        #expect(result.limits.first?.percent(remaining: false) == 34)
    }
}

// Claude's fullscreen TUI moves the cursor over blank cells instead of printing spaces.
@Test func menuSpacedByCursorMoves() async throws {
    let claude = try builtin("claude")
    try await fixture(raw + #"""
        printf '\033[?1049h\033[2J\033[HReady'
        expect '/'
        printf '\033[2J\033[H❯ /code-review\033[16CReview the diff\r\n❯ /'
        expect usag
        printf '\033[2J\033[H❯ /usage\033[22CPlan usage\r\n❯ /usag'
        expect e
        printf 'e'
        expect '\r'
        printf '\033[2J\033[HCurrent session\r\n███ 34%% used\r\n'
        sleep 1
        """#, name: "claude") { client in
        let result = try await client.fetch(claude)
        #expect(result.limits.first?.percent(remaining: false) == 34)
    }
}

@Test func kernelEchoIsNotReadiness() async throws {
    let claude = try builtin("claude")
    try await fixture(#"""
        stty -icanon echo
        printf '❯ Tip: /usage    Show plan\n'
        dd bs=1 count=1 of=unexpected 2>/dev/null
        """#, name: "claude", timeout: 0.6) { client in
        await #expect(throws: UsageError.self) { try await client.fetch(claude) }
        #expect((try? Data(contentsOf: client.directory.appending(path: "unexpected")).isEmpty) == true)
    }
}

@Test(arguments: ["echoOnly", "stale", "prefixOnly", "noEditorEcho", "suggestionOnly", "login", "trust", "update", "rateLimit"])
func refusesUnverifiedCommands(scenario: String) async throws {
    let claude = try builtin("claude")
    let script = raw + "scenario=\(scenario)\n" + #"""
        printf 'Welcome\r\n  /usage   Old suggestion\r\n'
        expect '/'
        case "$scenario" in
          echoOnly) touch checked; printf '/' ;;
          stale) touch checked; printf '\033[2J\033[H/\r\n  /usage   Old suggestion' ;;
          prefixOnly)
            printf '\033[2J\033[H/\r\n  /usage-export   Export'
            expect usag
            touch checked
            printf '\033[2J\033[H/usag\r\n  /usage-export   Export' ;;
          suggestionOnly)
            printf '\033[2J\033[H/\r\n  /usage  Usage'
            expect usage
            touch checked
            printf '\033[2J\033[H/\r\n  /usage' ;;
          *)
            printf '\033[2J\033[Hλ /\r\n  /usage  Usage'
            expect usage
            touch checked
            case "$scenario" in
              noEditorEcho) printf '\033[2J\033[Hλ /\r\n  /usage  Details' ;;
              login) printf '\033[2J\033[Hλ /usage\r\nSelect login method' ;;
              trust) printf '\033[2J\033[Hλ /usage\r\n%s\r\nDo you trust this folder?\r\n❯ Yes, I trust this folder' "$PWD" ;;
              update) printf '\033[2J\033[Hλ /usage\r\nUpdate now? [y/n]' ;;
              rateLimit) printf '\033[2J\033[Hλ /usage\r\nToo many requests' ;;
            esac ;;
        esac
        dd bs=1 count=1 of=unexpected 2>/dev/null
        """#
    try await fixture(script, name: "claude", timeout: 1.15) { client in
        await #expect(throws: UsageError.self) { try await client.fetch(claude) }
        #expect(FileManager.default.fileExists(atPath: client.directory.appending(path: "checked").path))
        let bytes = try? Data(contentsOf: client.directory.appending(path: "unexpected"))
        #expect((bytes?.count ?? 0) == 0)
    }
}

@Test(arguments: [true, false]) func claudeResetRequiresDedicatedCommandAndConfirmation(succeeds: Bool) async throws {
    let claude = try builtin("claude")
    let usage = try claude.parse("Current session 99% used\n1 reset available")
    let script = raw + #"""
        printf 'Welcome'
        expect '/'
        printf '\033[2J\033[H/\r\n  /reset   Clear chat\r\n  /limit-reset   Redeem a reset'
        expect limit-reset
        printf '\033[2J\033[H/limit-reset'
        expect '\r'
        touch requested
        printf '\033[2J\033[H'

        """# + (succeeds ? "printf 'Your limit has been reset'" : "printf 'Are you sure?'; read -r line && touch unexpected")
    try await fixture(script, name: "claude") { client in
        if succeeds { try await client.reset(claude, usage: usage) }
        else { await #expect(throws: UsageError.unconfirmed) { try await client.reset(claude, usage: usage) } }
        #expect(FileManager.default.fileExists(atPath: client.directory.appending(path: "requested").path))
        #expect(!FileManager.default.fileExists(atPath: client.directory.appending(path: "unexpected").path))
    }
}

private let probe = #"""
    [ "$*" = app-server ] || exit 1
    IFS= read -r line
    case "$line" in *'"method":"initialize"'*'"explicitGatewayOauth":true'*) ;; *) exit 1 ;; esac
    printf '%s\n' '{"id":"1","result":{}}'
    IFS= read -r line
    [ "$line" = '{"method":"initialized"}' ] || exit 1
    IFS= read -r line
    case "$line" in *'"method":"account/gatewayOAuth/read"'*) ;; *) exit 1 ;; esac

    """#

@Test(arguments: [#"{"id":"2","error":{"code":-32601,"message":"method not found"}}"#,
                  #"{"id":"2","result":{"required":true,"status":"notReady"}}"#,
                  #"{"id":"2","result":{}}"#])
func codexStopsAtUnverifiedGateway(reply: String) async throws {
    let codex = try builtin("codex")
    try await fixture(probe + "printf '%s\\n' '\(reply)'\nIFS= read -r line && touch unexpected", name: "codex") { client in
        let issue = reply.contains("notReady") ? UsageError.signIn : UsageError.unsupported
        await #expect(throws: issue) { try await client.fetch(codex) }
        #expect(!FileManager.default.fileExists(atPath: client.directory.appending(path: "unexpected").path))
    }
}

private let authorized = probe + #"""
    printf '%s\n' '{"id":"2","result":{"required":true,"status":"succeeded"}}'
    IFS= read -r line

    """#

@Test func codexSignedOutDoesNotStartLogin() async throws {
    let codex = try builtin("codex")
    try await fixture(authorized + #"""
        case "$line" in *'"method":"account/rateLimits/read"'*) ;; *) exit 1 ;; esac
        printf '%s\n' '{"id":"3","error":{"code":-32600,"message":"chatgpt authentication required to read rate limits"}}'
        IFS= read -r line && touch unexpected
        """#, name: "codex") { client in
        await #expect(throws: UsageError.signIn) { try await client.fetch(codex) }
        #expect(!FileManager.default.fileExists(atPath: client.directory.appending(path: "unexpected").path))
    }
}

@Test(arguments: ["reset", "nothingToReset", "noCredit", "alreadyRedeemed", "disconnect"])
func codexResetRequiresExplicitSuccess(outcome: String) async throws {
    let codex = try builtin("codex")
    let usage = try codex.parse(#"{"rateLimits":{"primary":{"usedPercent":99}},"rateLimitResetCredits":{"availableCount":1}}"#)
    let script = authorized + "outcome=\(outcome)\n" + #"""
        case "$line" in *'"method":"account/rateLimitResetCredit/consume"'*'"idempotencyKey":'*) ;; *) exit 1 ;; esac
        printf '%s\n' "$line" >> attempts
        [ "$outcome" != disconnect ] || exit 1
        printf '{"id":"3","result":{"outcome":"%s"}}\n' "$outcome"
        IFS= read -r line && printf '%s\n' "$line" >> attempts
        """#
    try await fixture(script, name: "codex") { client in
        if outcome == "reset" {
            try await client.reset(codex, usage: usage)
        } else {
            let issue: UsageError = outcome == "noCredit" ? .noCredit : outcome == "nothingToReset" ? .nothingToReset : .unconfirmed
            await #expect(throws: issue) { try await client.reset(codex, usage: usage) }
        }
        let attempts = try Data(contentsOf: client.directory.appending(path: "attempts"))
        let message = try #require(JSONSerialization.jsonObject(with: attempts) as? [String: Any])
        let params = try #require(message["params"] as? [String: String])
        #expect(UUID(uuidString: params["idempotencyKey"] ?? "") != nil)
    }
}
