import Foundation

struct WallClockSchedule: Equatable, Sendable {
    let months: Set<Int>
    let hours: [Int]
    let minutes: [Int]

    init(months: Set<Int>, hours: Set<Int>, minutes: Set<Int>) {
        self.months = months
        self.hours = hours.sorted()
        self.minutes = minutes.sorted()
    }

    func next(
        after date: Date, startingAt start: Date? = nil, until: Date? = nil, calendar: Calendar,
        matchingHour: (Date, Int) -> Bool = { _, _ in true },
        matchingDay: (Date, Int, Int) -> Bool
    ) -> Date? {
        guard let horizon = calendar.date(byAdding: .year, value: 5, to: date) else { return nil }
        let limit = min(until ?? horizon, horizon)
        let cursor = start.map { max(date, $0.addingTimeInterval(-1)) } ?? date
        guard cursor < limit else { return nil }
        let firstDay = calendar.startOfDay(for: cursor)
        let afterTime = calendar.dateComponents([.hour, .minute], from: cursor)
        var day = firstDay
        while day <= limit {
            var local = calendar.dateComponents([.era, .year, .month, .day], from: day)
            guard let month = local.month, let dayNumber = local.day else { return nil }
            let monthMatches = months.isEmpty || months.contains(month)
            if monthMatches, matchingDay(day, dayNumber, calendar.component(.weekday, from: day)) {
                for hour in hours where day != firstDay || hour >= (afterTime.hour ?? 0) {
                    guard matchingHour(day, hour) else { continue }
                    local.hour = hour
                    for minute in minutes {
                        if day == firstDay, hour == afterTime.hour, minute <= (afterTime.minute ?? 0) { continue }
                        local.minute = minute
                        guard let run = calendar.date(from: local), run > cursor else { continue }
                        let actual = calendar.dateComponents([.day, .hour, .minute], from: run)
                        if actual.day == dayNumber, actual.hour == hour, actual.minute == minute {
                            return run <= limit ? run : nil
                        }
                    }
                }
            }
            guard let next = calendar.dateInterval(of: monthMatches ? .day : .month, for: day)?.end,
                  next > day else { return nil }
            day = next
        }
        return nil
    }
}
