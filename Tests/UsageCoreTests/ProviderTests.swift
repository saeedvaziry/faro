import CryptoKit
import Foundation
import Testing
@testable import UsageCore

private func provider(_ id: String) throws -> Provider {
    let catalog = Catalog()
    #expect(catalog.issues == [])
    return try #require(catalog.providers.first { $0.id == id })
}

@Test func bundledProviders() {
    let catalog = Catalog()
    #expect(catalog.issues.isEmpty)
    #expect(catalog.providers.map(\.id) == Catalog.builtins)
}

@Test func claudeUsage() throws {
    let p = try provider("claude")
    let usage = try p.parse("""
      Current session
      ████████████ 62% used
      Resets 12:20pm (Europe/Paris)
      Current week (all models) · Resets Oct 27, 8am (Europe/Paris)
      ███ 13% used
      Current week (Sonnet only)
      0% used
      /limit-reset to use your full reset · 2 left · use by Dec 10
      """)
    #expect(usage.limits.map(\.used) == [62, 13, 0])
    #expect(usage.limits.last?.id == "weekly_sonnet")
    #expect(usage.limits.last?.label == "Sonnet · Weekly")
    #expect(usage.limits.first?.reset == "12:20pm (Europe/Paris)")
    #expect(usage.resets == 2)
    #expect(try p.resetCommand().steps?.first?.command == "/limit-reset")
}

// Claude Code 2.1 on a Max plan, as /usage draws it: the Fable week has its own limit.
@Test func claudeModelWeeks() throws {
    let usage = try provider("claude").parse("""
      Current session
      ████┃                                              10% used
      Resets 4:30am (Europe/Berlin) · 28m of 5h
      Current week (all models)
      ████████████████████████┃                          49% used
      Resets Dec 19 at 3pm (Europe/Berlin) · day 4 of 7
      Current week (Fable)
      █▌                      ┃                          3% used
      Resets Dec 19 at 3pm (Europe/Berlin)
      What's contributing to your usage?
      67%  Start fresh when you switch tasks · run /clear
      """)
    #expect(usage.limits.map(\.id) == ["5h", "weekly", "weekly_fable"])
    #expect(usage.limits.map(\.used) == [10, 49, 3])
    let fable = try #require(usage.limits.last)
    #expect(fable.label == "Fable · Weekly")
    #expect(fable.reset == "Dec 19 at 3pm (Europe/Berlin)")
    #expect(fable.window == 604800)
}

@Test func codexUsesReportedWindowsAndCredits() throws {
    let p = try provider("codex")
    #expect(p.command == "codex app-server")
    let usage = try p.parse("""
      {"rateLimits":{"primary":{"usedPercent":99}},"rateLimitsByLimitId":{"codex":{
        "primary":{"windowDurationMins":300,"usedPercent":45,"resetsAt":1810000000},
        "secondary":{"windowDurationMins":10080,"usedPercent":30,"resetsAt":1810000200}
      }},"rateLimitResetCredits":{"availableCount":3}}
      """)
    #expect(usage.limits.map(\.id) == ["5h", "weekly"])
    #expect(usage.limits.map(\.used) == [45, 30])
    #expect(usage.limits.last?.resetAt == 1810000200)
    #expect(usage.resets == 3)
    #expect(try p.resetCommand().finish == ["reset"])
    let weekly = try p.parse(#"{"rateLimits":{"primary":{"windowDurationMins":10080,"usedPercent":1}}}"#)
    #expect(weekly.limits.map(\.id) == ["weekly"])
    #expect(weekly.resets == nil)
    #expect(throws: UsageError.self) { try p.parse(#"{"rateLimits":{"credits":{"hasCredits":true}}}"#) }
}

@Test func grokHasNoSyntheticFiveHour() throws {
    let p = try provider("grok")
    let usage = try p.parse("Weekly limit (SuperGrok)\n\n█████░░░░░ 50%\nResets: May 29, 00:00")
    #expect(usage.limits.map(\.id) == ["weekly"])
    #expect(usage.limits.first?.used == 50)
    #expect(usage.limits.first?.reset == "May 29, 00:00")
    #expect(!p.canReset)
}

@Test func opencodeWorkspace() throws {
    let usage = try provider("opencode").parse("""
    {"data":{"go":{"rolling":{"percent":0,"resetsAt":1810000000000},
      "weekly":{"percent":22.5}, "monthly":{"percent":97}}, "budgets":[{"spent":3}]}}
    """)
    #expect(usage.limits.map(\.used) == [0, 22.5, 97])
    #expect(usage.limits.first?.resetAt == 1810000000)
}

@Test func antigravityPerModel() throws {
    let usage = try provider("antigravity").parse("""
    {"command":{"data":{"groups":[{"name":"Gemini Models","buckets":[
      {"window":"weekly","remaining_fraction":0.75,"reset_time":"2026-12-05T11:36:33Z"},
      {"window":"5h","remaining_fraction":0.25,"reset_time":null}]},
      {"name":"Claude and GPT models","buckets":[{"id":"3p-5h","window":"5h","remaining_fraction":0}]}]}}}
    """)
    #expect(usage.limits.map(\.used) == [75,25,100])
    #expect(usage.limits.map(\.id) == ["5h","weekly","3p-5h"])
    #expect(usage.limits[1].resetDate != nil)
}

@Test func copilotUsesPlanMetersOnly() throws {
    let p = try provider("copilot")
    #expect(p.command == "copilot → /usage")
    let usage = try p.parse("""
      Activity · last 180 days · 861 messages
      AI Credits 2.72 (22h 1m 8s)
      Tokens     ↑ 23.3k (11.8k cached) • ↓ 179
      Plan       ███ 35% used • resets in 27 days
      Session    ███ 76% left • resets in 2 hours
      Weekly     ███ 15% used • resets on Monday
      """)
    #expect(usage.limits.map(\.id) == ["session", "weekly", "monthly"])
    #expect(usage.limits.map(\.used) == [24, 15, 35])
    #expect(usage.limits.last?.reset == "in 27 days")
    #expect(throws: UsageError.self) { try p.parse("Session 3 min · Tokens 120 · Context 47% used\nAI Credits 2.72") }
}

@Test func rejectsUnverifiedTerminalInput() {
    for input in ["usage", "/", "/usage arg", "/usage\r", "/usage\u{1B}", "/usage\t", "/usage\n", "/usage/extra"] {
        #expect(!Invocation.validCommand(input))
    }
    #expect(Invocation.validCommand("/limit-reset"))
    #expect(throws: UsageError.self) {
        try Provider(source: """
            return {id="test",name="Test",icon="star",cli="example",read={steps={{key="enter"}},finish={"Done"}},
                    weekly=function() return 100 end}
            """)
    }
}

@Test func luaInteractionHasABoundedNumberOfOperations() throws {
    let p = try Provider(source: """
        return {id="test",name="Test",icon="star",cli="example",
                usage=function(t) while true do t:waitForIdle() end end}
        """)
    var calls = 0
    #expect(throws: UsageError.self) {
        try p.fetch { _ in calls += 1; return "fixture" }
    }
    #expect(calls == 12)
}

@Test func customScriptAndIsolation() throws {
    let source = """
        assert(not io and not os and not dofile and not loadfile and not require and not coroutine)
        return {id="extra",name="Example",icon="star",cli="example",read={args={"usage"}},
            five_hour=function(t) return tonumber(t) end,
            weekly=function() return {used=12,reset="Tuesday"} end,
            resets=function() return 1, "Expires Tuesday" end,
            reset=function() return {args={"redeem"},finish={"Done"}} end}
        """
    let p = try Provider(source: source)
    let usage = try p.parse("33")
    #expect(usage.limits.map(\.used) == [33,12])
    #expect(usage.resetDetail == "Expires Tuesday")
    #expect(try p.resetCommand().args == ["redeem"])
    #expect(throws: UsageError.self) { try p.parse("200") }
    #expect(throws: UsageError.self) { try Provider(source: "while true do end") }
    #expect(throws: UsageError.self) { try Provider(source: "return string.rep('x', 10000000)") }
}

@Test func builtinsLiveInTheFolder() throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: "bar-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: folder) }
    let file = { (id: String) in folder.appending(path: id + ".lua") }

    // First run copies every built-in, all of them shipped as they are.
    var catalog = Catalog(directory: folder)
    #expect(Set(catalog.providers.map(\.id)) == Set(Catalog.builtins))
    #expect(catalog.providers.allSatisfy(Catalog.isShipped))
    #expect(catalog.missing.isEmpty)

    // A deleted built-in stays deleted until restored, even when an update ships a new version of it.
    try FileManager.default.removeItem(at: file("grok"))
    catalog = Catalog(directory: folder)
    #expect(catalog.missing == ["grok"])
    let manifestFile = folder.appending(path: ".builtins.json")
    var shipped = try JSONDecoder().decode([String: String].self, from: Data(contentsOf: manifestFile))
    shipped["grok"] = "an older version's fingerprint"
    try JSONEncoder().encode(shipped).write(to: manifestFile)
    catalog = Catalog(directory: folder)
    #expect(catalog.missing == ["grok"])
    #expect(!FileManager.default.fileExists(atPath: file("grok").path))
    try Catalog.restore(catalog.missing, into: folder)
    #expect(Catalog(directory: folder).missing.isEmpty)

    // An edited built-in is the user's: kept, and no longer shipped.
    let edited = try String(contentsOf: file("claude"), encoding: .utf8) + "\n-- mine\n"
    try edited.write(to: file("claude"), atomically: true, encoding: .utf8)
    catalog = Catalog(directory: folder)
    #expect(try String(contentsOf: file("claude"), encoding: .utf8) == edited)
    #expect(catalog.providers.first { $0.id == "claude" }.map(Catalog.isShipped) == false)

    // An untouched copy of an older version is replaced by the shipped one.
    let old = "return { id = 'codex', name = 'Old', icon = 'codex', cli = 'codex', read = { args = { 'x' } }, five_hour = function() return 1 end }"
    try old.write(to: file("codex"), atomically: true, encoding: .utf8)
    let manifest = folder.appending(path: ".builtins.json")
    var installed = try JSONDecoder().decode([String: String].self, from: Data(contentsOf: manifest))
    installed["codex"] = Data(SHA256.hash(data: Data(old.utf8))).base64EncodedString()
    try JSONEncoder().encode(installed).write(to: manifest)
    catalog = Catalog(directory: folder)
    #expect(catalog.providers.first { $0.id == "codex" }.map(Catalog.isShipped) == true)
}

@Test func ownFileUnderABuiltinNameIsKept() throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: "bar-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: folder) }
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let mine = "return { id = 'grok', name = 'Mine', icon = 'grok', cli = 'grok', read = { args = { 'x' } }, five_hour = function() return 1 end }"
    try mine.write(to: folder.appending(path: "grok.lua"), atomically: true, encoding: .utf8)
    _ = Catalog(directory: folder)
    _ = Catalog(directory: folder)
    #expect(try String(contentsOf: folder.appending(path: "grok.lua"), encoding: .utf8) == mine)
}
