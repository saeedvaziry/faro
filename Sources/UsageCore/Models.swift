import Foundation

public struct UsageError: LocalizedError, Equatable, Sendable {
    public let message: String
    public var errorDescription: String? { message }
    public init(_ message: String) { self.message = message }

    public static let folderPrompt = UsageError("Review the CLI’s folder prompt in Terminal.")
    static let signIn = UsageError("Sign in using the CLI, then retry.")
    static let unsupported = UsageError("This CLI version doesn’t support the usage check. Update it and retry.")
    static let noCredit = UsageError("No resets available.")
    static let nothingToReset = UsageError("No usage window is eligible for a reset.")
    static let unconfirmed = UsageError("Reset not confirmed. Check the CLI before trying again.")
    static let timeout = UsageError("The CLI didn’t respond in time.")
    static let connection = UsageError("Terminal connection failed.")
    static let invalidStep = UsageError("Invalid terminal steps.")
    static let rateLimited = UsageError("The CLI is rate limiting usage checks. Try again later.")

    static func blocker(_ text: String) -> UsageError? {
        if let prompt = promptBlocker(text) { return prompt }
        return text.split(whereSeparator: \.isNewline).contains { isRateLimitFailure(String($0)) } ? .rateLimited : nil
    }

    static func isRateLimitFailure(_ row: String) -> Bool {
        // A help or menu description can mention being rate limited without
        // reporting a failed request. Look for an error, not just the phrase.
        let line = row.lowercased().drop { !$0.isLetter && !$0.isNumber && $0 != "/" }
        let failures = ["too many requests", "rate limited", "rate limit exceeded", "rate limit error",
                        "rate_limit_error", "http 429", "429 too many requests"]
        if failures.contains(where: line.hasPrefix) { return true }
        guard line.contains("error") || line.contains("failed") || line.contains("unable to") else { return false }
        return failures.contains(where: line.contains) || line.contains(/\b429\b/)
    }

    static func promptBlocker(_ text: String) -> UsageError? {
        let lower = text.lowercased()
        if ["trust this folder", "trust the files in", "project you created or one you trust", "trust this directory",
            "do you trust the contents", "trust this workspace", "trust this project"].contains(where: lower.contains) {
            return .folderPrompt
        }
        if ["not logged in", "sign in with", "please log in", "please sign in", "select login method",
            "not authenticated", "authentication required", "login required", "open your browser",
            "paste the code", "enter your api key", "log in with", "sign in to continue"].contains(where: lower.contains) {
            return .signIn
        }
        if ["do you want to proceed", "are you sure", "press enter to continue", "press enter to confirm",
            "select a theme", "choose a theme", "choose the text style", "allow access", "do you want to allow",
            "update now?", "[y/n]", "(y/n)"].contains(where: lower.contains) {
            return UsageError("The CLI is waiting for a decision. Review it in Terminal.")
        }
        return nil
    }
}

public struct Limit: Decodable, Identifiable, Equatable, Sendable {
    public let id: String
    public let label: String
    public let used: Double
    public let reset: String?
    public let resetAt: Double?
    /// The window's length in seconds, when the provider reports it.
    public let window: Double?

    public var resetDate: Date? {
        if let resetAt { return Date(timeIntervalSince1970: resetAt) }
        guard let reset else { return nil }
        return try? Date(reset, strategy: .iso8601)
    }

    /// The window's length: reported by the provider, or known from a conventional ID.
    public var length: TimeInterval? {
        if let window, window > 0 { return window }
        switch id {
        case "5h": return 5 * 3600
        case "weekly": return 7 * 86400
        case "monthly": return 30 * 86400
        default: return nil
        }
    }

    public func percent(remaining: Bool) -> Int {
        let rounded = Int(used.rounded())
        return remaining ? 100 - rounded : rounded
    }

    /// Resolves a reset phrase to a timestamp once, at the time of the reading,
    /// so relative phrases such as "in 2 hours" keep their meaning later.
    func resolved(at now: Date) -> Limit {
        guard resetAt == nil, let date = ResetText.date(reset, now: now) else { return self }
        return Limit(id: id, label: label, used: used, reset: reset, resetAt: date.timeIntervalSince1970, window: window)
    }

    public func pace(at now: Date) -> Pace { Pace(limit: self, now: now) }
}

/// How usage compares with the time that has passed in a window.
public struct Pace: Equatable, Sendable {
    public enum State: Int, Comparable, Sendable {
        /// The window's length or reset time is unknown.
        case unknown
        /// At this rate the limit lasts until it refills.
        case under
        /// Usage is close to an even pace.
        case even
        /// At this rate the limit runs out before it refills.
        case over
        public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
    }

    /// Too little of the window has passed for a forecast to mean anything.
    static let minimumElapsed = 0.05
    /// Maximum distance from an even pace that still counts as on pace.
    static let evenTolerance = 0.05

    public let state: State
    /// Share of the window that has passed, from 0 to 1.
    public let elapsed: Double?
    public let runsOut: Date?
    public let refills: Date?

    init(limit: Limit, now: Date) {
        refills = limit.resetDate
        let used = min(max(limit.used, 0), 100) / 100
        guard let refills, let length = limit.length, refills > now else {
            state = .unknown
            elapsed = nil
            runsOut = nil
            return
        }
        let passed = length - refills.timeIntervalSince(now)
        guard passed >= 0 else {
            state = .unknown
            elapsed = nil
            runsOut = nil
            return
        }
        let fraction = passed / length
        elapsed = fraction
        if used >= 1 {
            state = .over
            runsOut = now
            return
        }
        guard used > 0, fraction >= Self.minimumElapsed else {
            state = .under
            runsOut = nil
            return
        }
        let band = min(Self.evenTolerance, fraction * 0.15)
        if used > fraction + band {
            state = .over
            runsOut = now.addingTimeInterval(passed / used - passed)
        } else if used >= fraction - band {
            state = .even
            runsOut = nil
        } else {
            state = .under
            runsOut = nil
        }
    }
}

public struct Usage: Decodable, Sendable {
    public let limits: [Limit]
    public let resets: Int?
    public let resetDetail: String?

    /// The window most in need of attention: the worst pace, then the earliest
    /// run-out time, then the most used.
    public func mostUrgent(at now: Date) -> Limit? {
        limits.max { a, b in
            let (pa, pb) = (a.pace(at: now), b.pace(at: now))
            let (ra, rb) = (max(pa.state, .under), max(pb.state, .under))
            if ra != rb { return ra < rb }
            if let ea = pa.runsOut, let eb = pb.runsOut, ea != eb { return ea > eb }
            return a.used < b.used
        }
    }

    func validated(at now: Date = Date()) throws -> Self {
        guard !limits.isEmpty else { throw UsageError("No plan limits reported. Check your CLI and plan.") }
        guard limits.count <= 32, Set(limits.map(\.id)).count == limits.count,
              limits.allSatisfy({ !$0.id.isEmpty && !$0.label.isEmpty && (0...100).contains($0.used)
                  && $0.id.count <= 64 && $0.label.count <= 64 && ($0.reset?.count ?? 0) <= 120
                  && (0...253402300799).contains($0.resetAt ?? 0) && (0...31_622_400).contains($0.window ?? 0) }),
              (0...10000).contains(resets ?? 0), (resetDetail?.count ?? 0) <= 120
        else { throw UsageError("The provider returned invalid limits.") }
        return Usage(limits: limits.map { $0.resolved(at: now) }, resets: resets, resetDetail: resetDetail)
    }
}

// Lua yields a single operation at a time; it never receives the PTY descriptor.
struct TerminalAction: Decodable {
    enum Operation: String, Decodable { case slash, idle, request, notify, fail }
    let op: Operation
    let value: String?
    let params: String?
    let milliseconds: Int?
}

struct Step: Decodable, Sendable {
    let when: [String]?
    let require: String?
    let command: String?
    let key: String?

    var bytes: String? {
        switch key {
        case "enter": "\r"
        case "up": "\u{1B}[A"
        case "down": "\u{1B}[B"
        case "tab": "\t"
        case "escape": "\u{1B}"
        default: nil
        }
    }
}

struct Invocation: Decodable, Sendable {
    enum Mode: String, Decodable { case interactive, rpc }
    let mode: Mode?
    let args: [String]?
    let steps: [Step]?
    let finish: [String]?

    static func validCommand(_ text: String) -> Bool {
        text.wholeMatch(of: /\/[A-Za-z0-9][A-Za-z0-9_:-]{0,62}/) != nil
    }

    func validated() throws -> Self {
        let steps = steps ?? []
        guard steps.count <= 12, (args ?? []).allSatisfy({ !$0.contains("\0") }),
              finish.map({ !$0.isEmpty && $0.allSatisfy { !$0.isEmpty } }) ?? true,
              steps.isEmpty || (mode == nil && finish != nil),
              steps.allSatisfy({ step in
                  if let when = step.when, when.isEmpty || when.contains("") { return false }
                  if let command = step.command { return step.key == nil && Self.validCommand(command) }
                  return step.when != nil && step.bytes != nil
              }) else { throw UsageError.invalidStep }
        return self
    }
}
