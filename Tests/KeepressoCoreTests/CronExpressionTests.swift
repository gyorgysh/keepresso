import Testing
import Foundation
@testable import KeepressoCore

private func utc() -> Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "UTC")!
    return c
}

private func at(_ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int, _ cal: Calendar) -> Date {
    cal.date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi))!
}

@Test func cronDailyFiresAtTheHourAndIsStrictlyAfter() {
    let cal = utc()
    let cron = CronExpression("0 9 * * *")!
    #expect(cron.next(after: at(2026, 1, 1, 8, 0, cal), calendar: cal) == at(2026, 1, 1, 9, 0, cal))
    #expect(cron.next(after: at(2026, 1, 1, 9, 0, cal), calendar: cal) == at(2026, 1, 2, 9, 0, cal))
    #expect(cron.next(after: at(2026, 1, 1, 9, 30, cal), calendar: cal) == at(2026, 1, 2, 9, 0, cal))
}

@Test func cronWeekdaysSkipTheWeekend() {
    let cal = utc()
    let cron = CronExpression("0 9 * * 1-5")!
    #expect(cron.next(after: at(2026, 1, 2, 10, 0, cal), calendar: cal) == at(2026, 1, 5, 9, 0, cal))
}

@Test func cronWeeklyOnFriday() {
    let cal = utc()
    let cron = CronExpression("0 16 * * 5")!
    #expect(cron.next(after: at(2026, 1, 1, 0, 0, cal), calendar: cal) == at(2026, 1, 2, 16, 0, cal))
    #expect(cron.next(after: at(2026, 1, 2, 16, 0, cal), calendar: cal) == at(2026, 1, 9, 16, 0, cal))
}

@Test func cronStepMinutesAndHours() {
    let cal = utc()
    #expect(CronExpression("*/15 * * * *")!.next(after: at(2026, 1, 1, 10, 7, cal), calendar: cal)
            == at(2026, 1, 1, 10, 15, cal))
    #expect(CronExpression("0 */6 * * *")!.next(after: at(2026, 1, 1, 1, 0, cal), calendar: cal)
            == at(2026, 1, 1, 6, 0, cal))
}

@Test func cronMonthlyOnTheFirst() {
    let cal = utc()
    let cron = CronExpression("0 9 1 * *")!
    #expect(cron.next(after: at(2026, 1, 15, 0, 0, cal), calendar: cal) == at(2026, 2, 1, 9, 0, cal))
}

@Test func cronDayOfMonthOrDayOfWeekIsAUnion() {
    let cal = utc()
    let cron = CronExpression("0 0 13 * 5")!
    #expect(cron.next(after: at(2026, 1, 10, 0, 0, cal), calendar: cal) == at(2026, 1, 13, 0, 0, cal))
}

@Test func cronNextOccurrencesAreOrderedAndStrictlyIncreasing() {
    let cal = utc()
    let runs = CronExpression("0 9 * * *")!.nextOccurrences(after: at(2026, 1, 1, 0, 0, cal), count: 3, calendar: cal)
    #expect(runs == [at(2026, 1, 1, 9, 0, cal), at(2026, 1, 2, 9, 0, cal), at(2026, 1, 3, 9, 0, cal)])
}

@Test func cronRejectsMalformedExpressions() {
    #expect(CronExpression("bad") == nil)
    #expect(CronExpression("* * *") == nil)
    #expect(CronExpression("99 * * * *") == nil)
    #expect(CronExpression("0 9 * * 8") == nil)
    #expect(CronExpression("0 9 * * *") != nil)
}

@Test func cronFiresAtLocalWallClockAcrossDaylightSaving() {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "America/New_York")!
    let daily9 = CronExpression("0 9 * * *")!
    #expect(daily9.nextOccurrences(after: at(2026, 3, 7, 12, 0, cal), count: 2, calendar: cal)
            == [at(2026, 3, 8, 9, 0, cal), at(2026, 3, 9, 9, 0, cal)])
    let at230 = CronExpression("30 2 * * *")!
    #expect(at230.next(after: at(2026, 3, 8, 0, 0, cal), calendar: cal)
            == at(2026, 3, 9, 2, 30, cal))
}

@Test func cronImpossibleExpressionTerminatesWithNil() {
    let cal = utc()
    #expect(CronExpression("0 0 30 2 *")!.next(after: at(2026, 1, 1, 0, 0, cal), calendar: cal) == nil)
}

@Test func cronWildcardStepsIntersectWithTheOtherDayField() throws {
    let cal = utc()
    let start = at(2026, 12, 1, 12, 0, cal)
    let everyMonday = try #require(CronExpression("0 9 */1 * 1"))
    #expect(everyMonday.next(after: start, calendar: cal) == at(2026, 12, 7, 9, 0, cal))
    let oddMondays = try #require(CronExpression("0 9 */2 * 1"))
    #expect(oddMondays.nextOccurrences(after: start, count: 2, calendar: cal) == [
        at(2026, 12, 7, 9, 0, cal), at(2026, 12, 21, 9, 0, cal)
    ])
    let alternatingWeekdays = try #require(CronExpression("0 9 7 * */2"))
    #expect(alternatingWeekdays.next(after: start, calendar: cal) == at(2027, 1, 7, 9, 0, cal))
}

@Test(arguments: ["15 9 * * *", "15 9 * * 0"])
func cronAdvancesPastTheRepeatedHourForDailyAndWeeklySchedules(_ text: String) throws {
    var cal = utc()
    cal.timeZone = TimeZone(identifier: "Europe/Zurich")!
    let cron = try #require(CronExpression(text))
    #expect(cron.next(after: at(2026, 10, 25, 0, 0, cal), calendar: cal) == at(2026, 10, 25, 9, 15, cal))
}

@Test func cronReturnsTheFirstOccurrenceOfARepeatedLocalMinute() throws {
    var cal = utc()
    cal.timeZone = TimeZone(identifier: "Europe/Zurich")!
    let cron = try #require(CronExpression("30 2 * * *"))
    let first = at(2026, 10, 25, 0, 30, utc())
    let nextDay = at(2026, 10, 26, 2, 30, cal)
    #expect(cron.nextOccurrences(after: first.addingTimeInterval(-1), count: 2, calendar: cal) == [first, nextDay])
    #expect(cron.next(after: first.addingTimeInterval(3600), calendar: cal) == nextDay)
}

@Test func cronValidatesStepFieldsAndBoundsLargeSteps() throws {
    let cal = utc()
    for field in ["/", "*/", "/2", "*/0", ",1", "1,"] {
        #expect(CronExpression("\(field) * * * *") == nil)
    }
    let cron = try #require(CronExpression("1/\(Int.max) 9 * * *"))
    #expect(cron.next(after: at(2026, 1, 1, 9, 0, cal), calendar: cal) == at(2026, 1, 1, 9, 1, cal))
}

@Test func cronSkipsOnlyTheMissingMinutesOfAHalfHourClockChange() throws {
    var cal = utc()
    cal.timeZone = TimeZone(identifier: "Australia/Lord_Howe")!
    let cron = try #require(CronExpression("15,45 2 * * *"))
    #expect(cron.next(after: at(2026, 10, 3, 3, 0, cal), calendar: cal) == at(2026, 10, 4, 2, 45, cal))
}
