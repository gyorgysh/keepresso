import Foundation

/// A parsed 5-field cron expression (`minute hour day-of-month month day-of-week`)
/// covering the operators the schedulers actually emit: `*`, plain numbers,
/// `,` lists, `-` ranges, and `*/n` (or `a-b/n`) steps. It exists so a schedule
/// discovered from Claude Desktop (which stores tasks as cron, e.g. `0 9 * * *`)
/// can be turned into concrete upcoming run times to wake the Mac for.
///
/// Pure and injectable, mirroring the rest of ``KeepressoCore``: times are
/// resolved against a caller-supplied ``Calendar`` so tests pin a timezone
/// instead of depending on the machine's. Cron is wall-clock local time, which
/// is how Claude Desktop stores and shows it. A scheduler that pins its own
/// zone (Hermes Agent does) passes it as `timeZone`, which then overrides the
/// caller's calendar zone.
public struct CronExpression: Equatable, Sendable {
    /// How a restricted day-of-month and day-of-week combine. `.cron` follows
    /// Vixie cron: any field starting with `*` (including `*/n`) counts as
    /// unrestricted, so the other field alone decides. `.croniter` follows the
    /// Python library Hermes Agent uses, which treats only a bare `*` as
    /// unrestricted and ORs the fields otherwise.
    public enum DayMatching: Sendable {
        case cron, croniter
    }

    private let clock: WallClockSchedule
    private let timeZone: TimeZone?
    private let daysOfMonth: Set<Int>
    private let daysOfWeek: Set<Int>
    private let combineDaysByUnion: Bool

    /// Parse a standard 5-field expression. Returns `nil` for anything this
    /// codec doesn't speak (wrong field count, out-of-range value, names, or the
    /// non-schedule sentinels a "Manual" task carries), so the caller can simply
    /// skip an automation with no usable schedule.
    public init?(_ text: String, timeZone: TimeZone? = nil, dayMatching: DayMatching = .cron) {
        let fields = text.split(whereSeparator: \.isWhitespace).map(String.init)
        guard fields.count == 5,
              let mins = Self.parseField(fields[0], min: 0, max: 59),
              let hrs = Self.parseField(fields[1], min: 0, max: 23),
              let dom = Self.parseField(fields[2], min: 1, max: 31),
              let mon = Self.parseField(fields[3], min: 1, max: 12),
              let dowRaw = Self.parseField(fields[4], min: 0, max: 7)
        else { return nil }
        clock = WallClockSchedule(months: mon, hours: hrs, minutes: mins)
        daysOfMonth = dom
        daysOfWeek = Set(dowRaw.map { $0 == 7 ? 0 : $0 })  // cron allows 0 and 7 for Sunday
        switch dayMatching {
        case .cron:     combineDaysByUnion = !fields[2].hasPrefix("*") && !fields[4].hasPrefix("*")
        case .croniter: combineDaysByUnion = fields[2] != "*" && fields[4] != "*"
        }
        self.timeZone = timeZone
    }

    static func parseField(_ field: String, min: Int, max: Int) -> Set<Int>? {
        var result = Set<Int>()
        for part in field.split(separator: ",", omittingEmptySubsequences: false) {
            let stepSplit = part.split(separator: "/", maxSplits: 1, omittingEmptySubsequences: false)
            guard let base = stepSplit.first, !base.isEmpty else { return nil }
            var step = 1
            if stepSplit.count == 2 {
                guard let s = Int(stepSplit[1]), s > 0 else { return nil }
                step = s
            }
            var lo = min, hi = max
            if base == "*" {
            } else if let dash = base.firstIndex(of: "-") {
                guard let a = Int(base[..<dash]),
                      let b = Int(base[base.index(after: dash)...]) else { return nil }
                lo = a; hi = b
            } else if let v = Int(base) {
                lo = v
                hi = stepSplit.count == 2 ? max : v
            } else {
                return nil
            }
            guard lo >= min, hi <= max, lo <= hi else { return nil }
            var v = lo
            while true {
                result.insert(v)
                guard step <= hi - v else { break }
                v += step
            }
        }
        return result.isEmpty ? nil : result
    }

    /// The next run time strictly after `date`, or `nil` if none within a five
    /// year horizon (an impossible expression such as Feb 30). Skips whole
    /// months, days, and hours that can't match so the search stays cheap even
    /// for sparse schedules.
    public func next(after date: Date, calendar inputCalendar: Calendar) -> Date? {
        var calendar = inputCalendar
        if let timeZone { calendar.timeZone = timeZone }
        return clock.next(after: date, calendar: calendar) { _, day, weekday in
            let monthDayMatches = daysOfMonth.contains(day)
            let weekdayMatches = daysOfWeek.contains(weekday - 1)
            return combineDaysByUnion ? monthDayMatches || weekdayMatches : monthDayMatches && weekdayMatches
        }
    }

    /// The next `count` run times after `date`, in order.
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
