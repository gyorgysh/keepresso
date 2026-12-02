import Foundation

struct RecurrenceTimestamp: Equatable, Sendable {
    let components: DateComponents
    let timeZone: TimeZone?

    init?(_ text: String, timeZone: TimeZone? = nil) {
        guard let match = text.wholeMatch(of: #/([0-9]{4})([0-9]{2})([0-9]{2})(?:T([0-9]{2})([0-9]{2})([0-9]{2})(Z)?)?/#),
              match.7 == nil || timeZone == nil else { return nil }
        components = DateComponents(
            year: Int(match.1), month: Int(match.2), day: Int(match.3),
            hour: match.4.flatMap { Int($0) }, minute: match.5.flatMap { Int($0) },
            second: match.6.flatMap { Int($0) }
        )
        self.timeZone = match.7 == nil ? timeZone : .gmt
        var validationCalendar = Calendar(identifier: .gregorian)
        validationCalendar.timeZone = .gmt
        guard components.isValidDate(in: validationCalendar) else { return nil }
    }

    func date(in calendar: Calendar, endOfDay: Bool = false) -> Date? {
        var calendar = calendar
        if let timeZone { calendar.timeZone = timeZone }
        guard let date = calendar.date(from: components) else { return nil }
        if endOfDay, components.hour == nil {
            return calendar.dateInterval(of: .day, for: date)?.end.addingTimeInterval(-1)
        }
        return date
    }
}
