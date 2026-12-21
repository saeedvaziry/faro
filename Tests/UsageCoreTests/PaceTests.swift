import Foundation
import Testing
@testable import UsageCore

private let paris = TimeZone(identifier: "Europe/Paris")!
// Tuesday, December 15, 2026, 3:12 PM in Paris.
private let now: Date = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = paris
    return calendar.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 15, minute: 12))!
}()

private func local(_ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0, year: Int = 2026) -> Date {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = paris
    return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
}

@Test(arguments: [
    ("12:20pm (Europe/Paris)", local(12, 16, 12, 20)),
    ("3:30pm", local(12, 15, 15, 30)),
    ("Oct 27, 8am (Europe/Paris)", local(10, 27, 8, year: 2027)),
    ("May 29, 00:00", local(5, 29, 0, year: 2027)),
    ("Dec 19, 00:00", local(12, 19, 0)),
    ("10:00 on 21 Dec", local(12, 21, 10)),
    ("Fri 9am", local(12, 18, 9)),
    ("Tue 9:20 PM", local(12, 15, 21, 20)),
    ("on Monday", local(12, 21, 0)),
    ("18:20", local(12, 15, 18, 20)),
    ("tomorrow 2pm", local(12, 16, 14)),
])
func resetPhrases(text: String, expected: Date) {
    #expect(ResetText.date(text, now: now, timeZone: paris) == expected)
}

@Test func relativeResetPhrases() {
    #expect(ResetText.date("in 2 hours", now: now) == now.addingTimeInterval(7200))
    #expect(ResetText.date("in 3h 8m", now: now) == now.addingTimeInterval(11280))
    #expect(ResetText.date("in 27 days", now: now) == now.addingTimeInterval(27 * 86400))
    #expect(ResetText.date("soon", now: now) == nil)
    #expect(ResetText.date("25:00", now: now) == nil)
}

private func limit(_ id: String, used: Double, resetsIn: TimeInterval) -> Limit {
    Limit(id: id, label: id, used: used, reset: nil,
          resetAt: now.addingTimeInterval(resetsIn).timeIntervalSince1970, window: nil)
}

@Test func paceStates() throws {
    // 5-hour window with 3h 8m left: 37% of the time passed, 72% used.
    let fast = limit("5h", used: 72, resetsIn: 11280).pace(at: now)
    #expect(fast.state == .over)
    let runsOut = try #require(fast.runsOut)
    #expect(abs(runsOut.timeIntervalSince(now) - 2613) < 60)

    // Weekly window, 17% of the time passed, 41% used: over pace even with days left.
    let weekly = limit("weekly", used: 41, resetsIn: 5 * 86400 + 18 * 3600 + 48 * 60).pace(at: now)
    #expect(weekly.state == .over)
    #expect(weekly.runsOut != nil)

    // Halfway through a 5-hour window: around 50% used is on pace, below is under, above is over.
    let even = limit("5h", used: 50, resetsIn: 2.5 * 3600).pace(at: now)
    #expect(even.state == .even && even.runsOut == nil)
    #expect(limit("5h", used: 53, resetsIn: 2.5 * 3600).pace(at: now).state == .even)
    #expect(limit("5h", used: 44, resetsIn: 2.5 * 3600).pace(at: now).state == .under)
    #expect(limit("5h", used: 56, resetsIn: 2.5 * 3600).pace(at: now).state == .over)

    #expect(limit("5h", used: 34, resetsIn: 18 * 60).pace(at: now).state == .under)
    #expect(limit("weekly", used: 92, resetsIn: 86400).pace(at: now).state == .over)
    // 91% used with 1 hour left in a weekly window is still under pace, regardless of how little is left.
    let slow = limit("weekly", used: 91, resetsIn: 3600).pace(at: now)
    #expect(slow.state == .under && slow.runsOut == nil)
    // Reaching 100% before refill is always over pace.
    let maxed = limit("weekly", used: 100, resetsIn: 3600).pace(at: now)
    #expect(maxed.state == .over && maxed.runsOut == now)
    // Without a window length, pace stays unknown even at high usage.
    #expect(limit("session", used: 46, resetsIn: 7200).pace(at: now).state == .unknown)
    #expect(limit("session", used: 95, resetsIn: 7200).pace(at: now).state == .unknown)
    // Too early in a window to forecast.
    #expect(limit("weekly", used: 3, resetsIn: 7 * 86400 - 3600).pace(at: now).state == .under)
}

@Test func mostUrgentWindow() {
    let usage = Usage(limits: [limit("5h", used: 34, resetsIn: 18 * 60),
                               limit("weekly", used: 41, resetsIn: 5 * 86400)],
                      resets: nil, resetDetail: nil)
    #expect(usage.mostUrgent(at: now)?.id == "weekly")
}

@Test func readingsResolveResetText() throws {
    let usage = try Usage(limits: [Limit(id: "session", label: "Session", used: 10, reset: "in 2 hours",
                                         resetAt: nil, window: nil)], resets: nil, resetDetail: nil)
        .validated(at: now)
    #expect(usage.limits.first?.resetDate == now.addingTimeInterval(7200))
    #expect(usage.limits.first?.reset == "in 2 hours")
}
