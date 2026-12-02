import Foundation

/// A focused iCal RRULE evaluator for the recurrences Codex writes into its
/// `automation.toml`, e.g. `FREQ=WEEKLY;BYHOUR=16;BYMINUTE=0;BYDAY=FR`. Handles
/// the parts the schedulers actually emit: `FREQ` (hourly/daily/weekly/monthly),
/// `INTERVAL`, `WKST`, `DTSTART`, `UNTIL`, `BYMONTH`, `BYMONTHDAY` (including
/// negative month-end offsets), `BYDAY`, `BYHOUR`, `BYMINUTE`, and `BYSECOND=0`.
/// Dates are Gregorian, in the `DTSTART` time zone or else the caller's.
public struct RecurrenceRule: Equatable, Sendable {
    public enum Frequency: String, Sendable {
        case hourly = "HOURLY"
        case daily = "DAILY"
        case weekly = "WEEKLY"
        case monthly = "MONTHLY"
    }

    private static let weekdays = ["SU": 1, "MO": 2, "TU": 3, "WE": 4, "TH": 5, "FR": 6, "SA": 7]

    private let frequency: Frequency
    private let interval: Int
    private let firstWeekday: Int
    private let start: RecurrenceTimestamp?
    private let until: RecurrenceTimestamp?
    private let clock: WallClockSchedule
    private let byWeekday: Set<Int>
    private let byMonthDay: Set<Int>

    /// Parse an RRULE body, with or without the leading `RRULE:` prefix.
    /// Returns `nil` for anything it can't evaluate exactly (no `FREQ`, an
    /// unsupported part, an invalid value), so the caller skips the schedule
    /// instead of waking at the wrong times.
    public init?(_ text: String) {
        let lines = text.trimmingCharacters(in: .whitespacesAndNewlines).split(whereSeparator: \.isNewline)
        guard (1...2).contains(lines.count), var body = lines.last else { return nil }
        var start: RecurrenceTimestamp?
        if lines.count == 2 {
            guard let stamp = Self.startProperty(lines[0]) else { return nil }
            start = stamp
        }
        if body.uppercased().hasPrefix("RRULE:") { body = body.dropFirst(6) }

        var frequency: Frequency?
        var interval = 1, firstWeekday = 2
        var hours = Set<Int>(), minutes = Set<Int>(), months = Set<Int>()
        var weekdays = Set<Int>(), monthDays = Set<Int>()
        var until: RecurrenceTimestamp?
        var keys = Set<String>()
        for pair in body.split(separator: ";", omittingEmptySubsequences: false) {
            let parts = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            guard parts.count == 2, !parts[1].isEmpty else { return nil }
            let key = parts[0].uppercased()
            let value = String(parts[1])
            guard keys.insert(key).inserted else { return nil }
            switch key {
            case "FREQ":
                guard let parsed = Frequency(rawValue: value.uppercased()) else { return nil }
                frequency = parsed
            case "INTERVAL":
                guard let parsed = Int(value), parsed > 0 else { return nil }
                interval = parsed
            case "WKST":
                guard let parsed = Self.weekdays[value.uppercased()] else { return nil }
                firstWeekday = parsed
            case "BYHOUR":
                guard let parsed = Self.numbers(value, in: 0...23) else { return nil }
                hours = parsed
            case "BYMINUTE":
                guard let parsed = Self.numbers(value, in: 0...59) else { return nil }
                minutes = parsed
            case "BYMONTH":
                guard let parsed = Self.numbers(value, in: 1...12) else { return nil }
                months = parsed
            case "BYSECOND":
                guard Self.numbers(value, in: 0...0) != nil else { return nil }
            case "BYMONTHDAY":
                let days = value.split(separator: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
                monthDays = Set(days.filter { $0 != 0 && (-31...31).contains($0) })
                guard !monthDays.isEmpty else { return nil }
            case "BYDAY":
                for token in value.split(separator: ",", omittingEmptySubsequences: false) {
                    let code = token.trimmingCharacters(in: .whitespaces).uppercased()
                    guard let weekday = Self.weekdays[code] else { return nil }
                    weekdays.insert(weekday)
                }
            case "DTSTART":
                guard start == nil, let stamp = RecurrenceTimestamp(value) else { return nil }
                start = stamp
            case "UNTIL":
                guard let stamp = RecurrenceTimestamp(value) else { return nil }
                until = stamp
            default:
                return nil
            }
        }
        guard let frequency,
              interval == 1 || start != nil,
              frequency != .weekly || (monthDays.isEmpty && (!weekdays.isEmpty || start != nil)),
              frequency != .monthly || !monthDays.isEmpty || !weekdays.isEmpty || start != nil,
              keys.contains("BYSECOND") || (start?.components.second ?? 0) == 0 else { return nil }
        self.frequency = frequency
        self.interval = interval
        self.firstWeekday = firstWeekday
        self.start = start
        self.until = until
        self.byWeekday = weekdays
        self.byMonthDay = monthDays
        if hours.isEmpty { hours = frequency == .hourly ? Set(0...23) : [start?.components.hour ?? 0] }
        if minutes.isEmpty { minutes = [start?.components.minute ?? 0] }
        self.clock = WallClockSchedule(months: months, hours: hours, minutes: minutes)
    }

    private static func numbers(_ value: String, in range: ClosedRange<Int>) -> Set<Int>? {
        var result = Set<Int>()
        for token in value.split(separator: ",", omittingEmptySubsequences: false) {
            guard let number = Int(token.trimmingCharacters(in: .whitespaces)), range.contains(number) else { return nil }
            result.insert(number)
        }
        return result
    }

    private static func startProperty(_ line: Substring) -> RecurrenceTimestamp? {
        let parts = line.split(separator: ":", maxSplits: 1)
        guard parts.count == 2 else { return nil }
        let header = parts[0].uppercased()
        if header == "DTSTART" { return RecurrenceTimestamp(String(parts[1])) }
        let prefix = "DTSTART;TZID="
        guard header.hasPrefix(prefix.uppercased()),
              let zone = TimeZone(identifier: String(parts[0].dropFirst(prefix.count))) else { return nil }
        return RecurrenceTimestamp(String(parts[1]), timeZone: zone)
    }

    /// The next run strictly after `date`, or `nil` within five years. `BYDAY`
    /// and `BYMONTHDAY` are ANDed, matching RRULE (unlike cron's union).
    public func next(after date: Date, calendar inputCalendar: Calendar) -> Date? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = start?.timeZone ?? inputCalendar.timeZone
        let anchor = start?.date(in: calendar)
        let limit = until?.date(in: calendar, endOfDay: true)
        guard start == nil || anchor != nil, until == nil || limit != nil else { return nil }
        var weekdays = byWeekday, monthDays = byMonthDay
        if let anchor, weekdays.isEmpty {
            if frequency == .weekly { weekdays.insert(calendar.component(.weekday, from: anchor)) }
            if frequency == .monthly, monthDays.isEmpty { monthDays.insert(calendar.component(.day, from: anchor)) }
        }
        let hasNegativeDays = monthDays.contains { $0 < 0 }
        let anchorOrdinal = anchor.flatMap { intervalIndex(on: $0, calendar: calendar) }
        let anchorHour = start?.components.hour ?? 0
        let weekOffset = anchor.map { (calendar.component(.weekday, from: $0) - firstWeekday + 7) % 7 } ?? 0
        return clock.next(after: date, startingAt: anchor, until: limit, calendar: calendar, matchingHour: { day, hour in
            guard interval > 1 else { return true }
            guard let anchorOrdinal, let ordinal = intervalIndex(on: day, calendar: calendar) else { return false }
            let elapsed = ordinal - anchorOrdinal
            switch frequency {
            case .hourly: return (elapsed * 24 + hour - anchorHour).isMultiple(of: interval)
            case .weekly: return ((elapsed + weekOffset) / 7).isMultiple(of: interval)
            case .daily, .monthly: return elapsed.isMultiple(of: interval)
            }
        }) { day, number, weekday in
            guard weekdays.isEmpty || weekdays.contains(weekday) else { return false }
            if !monthDays.isEmpty, !monthDays.contains(number) {
                guard hasNegativeDays, let days = calendar.range(of: .day, in: .month, for: day),
                      monthDays.contains(number - days.upperBound) else { return false }
            }
            return true
        }
    }

    private func intervalIndex(on date: Date, calendar: Calendar) -> Int? {
        if frequency == .monthly {
            let parts = calendar.dateComponents([.year, .month], from: date)
            guard let year = parts.year, let month = parts.month else { return nil }
            return year * 12 + month
        }
        return calendar.ordinality(of: .day, in: .era, for: calendar.startOfDay(for: date))
    }

    public func nextOccurrences(after date: Date, count: Int, calendar: Calendar) -> [Date] {
        var result: [Date] = []
        var cursor = date
        for _ in 0..<max(0, count) {
            guard let n = next(after: cursor, calendar: calendar) else { break }
            result.append(n)
            cursor = n
        }
        return result
    }
}
