import Foundation

/// Turns the reset phrases CLIs print ("12:20pm (Europe/Paris)", "Oct 27, 8am",
/// "May 29, 00:00", "in 2 hours", "on Monday") into a date. Returns nil when the
/// phrase is not understood; callers then show the CLI's own text.
enum ResetText {
    private static let months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
    private static let weekdays = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"]

    static func date(_ text: String?, now: Date, timeZone: TimeZone = .current) -> Date? {
        guard let text, !text.isEmpty, text.count <= 120 else { return nil }
        if let iso = try? Date(text.trimmingCharacters(in: .whitespaces), strategy: .iso8601) { return iso }

        var zone = timeZone
        var rest = text
        if let match = rest.firstMatch(of: /\(\s*([A-Za-z_]+(?:\/[A-Za-z0-9_+\-]+)+|UTC|GMT)\s*\)/) {
            if let named = TimeZone(identifier: String(match.1)) { zone = named }
            rest.removeSubrange(match.range)
        }
        var s = rest.lowercased().replacingOccurrences(of: ",", with: " ")
            .trimmingCharacters(in: .whitespaces)

        if s.hasPrefix("in ") { return relative(s, now: now) }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone

        var hour: Int?, minute = 0
        if let m = s.firstMatch(of: /\b(\d{1,2})(?::(\d{2}))?\s*(am|pm|a\.m\.|p\.m\.)/) {
            guard let h = Int(m.1), (1...12).contains(h) else { return nil }
            minute = m.2.flatMap { Int($0) } ?? 0
            hour = m.3.hasPrefix("p") ? (h % 12) + 12 : h % 12
            s.removeSubrange(m.range)
        } else if let m = s.firstMatch(of: /\b(\d{1,2}):(\d{2})\b/) {
            hour = Int(m.1)
            minute = Int(m.2) ?? 0
            s.removeSubrange(m.range)
        }
        if let hour, !(0...23).contains(hour) { return nil }
        guard (0...59).contains(minute) else { return nil }

        var year: Int?
        if let m = s.firstMatch(of: /\b(20\d\d)\b/) {
            year = Int(m.1)
            s.removeSubrange(m.range)
        }
        let month = s.firstMatch(of: /\b(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\.?/)
            .flatMap { months.firstIndex(of: String($0.1)) }.map { $0 + 1 }
        let weekday = s.firstMatch(of: /\b(sun|mon|tue|wed|thu|fri|sat)[a-z]*\b/)
            .flatMap { weekdays.firstIndex(of: String($0.1)) }.map { $0 + 1 }
        let day = s.firstMatch(of: /\b(\d{1,2})(?:st|nd|rd|th)?\b/).flatMap { Int($0.1) }

        let h = hour ?? 0
        if let month, let day {
            guard (1...31).contains(day) else { return nil }
            var parts = DateComponents(year: year ?? calendar.component(.year, from: now),
                                       month: month, day: day, hour: h, minute: minute)
            guard var date = calendar.date(from: parts) else { return nil }
            if year == nil, date < now.addingTimeInterval(-86400) {
                parts.year! += 1
                date = calendar.date(from: parts) ?? date
            }
            return date
        }
        if let weekday {
            return calendar.nextDate(after: now, matching: DateComponents(hour: h, minute: minute, weekday: weekday),
                                     matchingPolicy: .nextTime)
        }
        if s.contains("tomorrow") {
            let start = calendar.startOfDay(for: now.addingTimeInterval(86400))
            return calendar.date(bySettingHour: h, minute: minute, second: 0, of: start)
        }
        if hour != nil {
            return calendar.nextDate(after: now, matching: DateComponents(hour: h, minute: minute),
                                     matchingPolicy: .nextTime)
        }
        return nil
    }

    private static func relative(_ s: String, now: Date) -> Date? {
        var seconds = 0.0
        for m in s.matches(of: /(\d+)\s*(minutes?|mins?|m|hours?|hrs?|h|days?|d|weeks?|w)\b/) {
            guard let n = Double(m.1) else { return nil }
            switch m.2.first {
            case "m": seconds += n * 60
            case "h": seconds += n * 3600
            case "d": seconds += n * 86400
            default: seconds += n * 604800
            }
        }
        return seconds > 0 ? now.addingTimeInterval(seconds) : nil
    }
}
