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

@Test func rruleDailyAtAnHour() {
    let cal = utc()
    let rule = RecurrenceRule("FREQ=DAILY;BYHOUR=9;BYMINUTE=0")!
    #expect(rule.next(after: at(2026, 1, 1, 8, 0, cal), calendar: cal) == at(2026, 1, 1, 9, 0, cal))
    #expect(rule.next(after: at(2026, 1, 1, 9, 0, cal), calendar: cal) == at(2026, 1, 2, 9, 0, cal))
}

@Test func rruleWeeklyOnFridayAcceptsThePrefix() {
    let cal = utc()
    let rule = RecurrenceRule("RRULE:FREQ=WEEKLY;BYHOUR=16;BYMINUTE=0;BYDAY=FR")!
    #expect(rule.next(after: at(2026, 1, 1, 0, 0, cal), calendar: cal) == at(2026, 1, 2, 16, 0, cal))
    #expect(rule.next(after: at(2026, 1, 2, 16, 0, cal), calendar: cal) == at(2026, 1, 9, 16, 0, cal))
}

@Test func rruleWeekdaysSkipTheWeekend() {
    let cal = utc()
    let rule = RecurrenceRule("FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR;BYHOUR=9;BYMINUTE=0")!
    #expect(rule.next(after: at(2026, 1, 2, 10, 0, cal), calendar: cal) == at(2026, 1, 5, 9, 0, cal))
}

@Test func rruleHourlyDefaultsToEveryHourAtTheMinute() {
    let cal = utc()
    let rule = RecurrenceRule("FREQ=HOURLY;BYMINUTE=0")!
    #expect(rule.next(after: at(2026, 1, 1, 10, 7, cal), calendar: cal) == at(2026, 1, 1, 11, 0, cal))
}

@Test func rruleMonthlyOnADayOfMonth() {
    let cal = utc()
    let rule = RecurrenceRule("FREQ=MONTHLY;BYMONTHDAY=1;BYHOUR=9;BYMINUTE=0")!
    #expect(rule.next(after: at(2026, 1, 15, 0, 0, cal), calendar: cal) == at(2026, 2, 1, 9, 0, cal))
}

@Test(arguments: [(2027, 28), (2028, 29)])
func rruleLastDayUsesEachMonthsLength(year: Int, februaryEnd: Int) {
    let cal = utc()
    let rule = RecurrenceRule("FREQ=MONTHLY;BYMONTHDAY=-1;BYHOUR=9")!
    #expect(rule.nextOccurrences(after: at(year, 1, 31, 9, 0, cal), count: 3, calendar: cal) == [
        at(year, 2, februaryEnd, 9, 0, cal), at(year, 3, 31, 9, 0, cal), at(year, 4, 30, 9, 0, cal)
    ])
}

@Test func rruleNegativeMonthDaySkipsShortMonthsAndCountsOverlapsOnce() {
    let cal = utc()
    let rule = RecurrenceRule("FREQ=MONTHLY;BYMONTHDAY=-31,31,-1")!
    #expect(rule.nextOccurrences(after: at(2027, 1, 30, 0, 0, cal), count: 5, calendar: cal) == [
        at(2027, 1, 31, 0, 0, cal), at(2027, 2, 28, 0, 0, cal), at(2027, 3, 1, 0, 0, cal),
        at(2027, 3, 31, 0, 0, cal), at(2027, 4, 30, 0, 0, cal)
    ])
}

@Test func rruleNegativeMonthDayAlsoRequiresTheGivenWeekday() {
    let cal = utc()
    let rule = RecurrenceRule("FREQ=MONTHLY;BYMONTHDAY=-2;BYDAY=FR")!
    #expect(rule.next(after: at(2027, 1, 1, 0, 0, cal), calendar: cal) == at(2027, 7, 30, 0, 0, cal))
}

@Test(arguments: ["BYMONTHDAY", "BYMONTHDAY=", "BYMONTHDAY=0", "BYMONTHDAY=-32,32", "BYMONTHDAY=bad,,"])
func rruleRejectsAnExplicitMonthDayWithNoUsableValues(_ field: String) {
    #expect(RecurrenceRule("FREQ=MONTHLY;\(field)") == nil)
}

@Test func rruleKeepsUsableMonthDaysAlongsideInvalidEntries() {
    let cal = utc()
    let rule = RecurrenceRule("FREQ=MONTHLY;BYMONTHDAY=0,-32,bad,+6, -1,32")!
    #expect(rule.nextOccurrences(after: at(2027, 1, 6, 0, 0, cal), count: 2, calendar: cal) == [
        at(2027, 1, 31, 0, 0, cal), at(2027, 2, 6, 0, 0, cal)
    ])
}

@Test func rruleMonthEndAdvancesThroughTheRepeatedHour() {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "Europe/Zurich")!
    let rule = RecurrenceRule("FREQ=MONTHLY;BYMONTHDAY=-1;BYHOUR=17")!
    #expect(rule.next(after: at(2027, 10, 30, 17, 0, cal), calendar: cal) == at(2027, 10, 31, 17, 0, cal))
}

@Test func rruleMonthEndRunsOnceWhenTheScheduledMinuteRepeats() {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "Europe/Zurich")!
    let rule = RecurrenceRule("FREQ=MONTHLY;BYMONTHDAY=-1;BYHOUR=2;BYMINUTE=30")!
    let first = at(2027, 10, 31, 0, 30, utc())
    let november = at(2027, 11, 30, 2, 30, cal)
    #expect(rule.nextOccurrences(after: first.addingTimeInterval(-1), count: 2, calendar: cal) == [first, november])
    #expect(rule.next(after: first.addingTimeInterval(3600), calendar: cal) == november)
}

@Test func rruleMonthEndSkipsANonexistentLocalTime() {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "Europe/Zurich")!
    let rule = RecurrenceRule("FREQ=MONTHLY;BYMONTHDAY=-1;BYHOUR=2;BYMINUTE=30")!
    #expect(rule.next(after: at(2024, 2, 29, 2, 30, cal), calendar: cal) == at(2024, 4, 30, 2, 30, cal))
}

@Test func rruleRequiresAFrequency() {
    #expect(RecurrenceRule("BYHOUR=9;BYMINUTE=0") == nil)
    #expect(RecurrenceRule("FREQ=DAILY;BYHOUR=9") != nil)
}

@Test(arguments: [
    "FREQ=DAILY;BYHOUR=25", "FREQ=DAILY;BYMINUTE=75",
    "FREQ=DAILY;BYHOUR=9,25", "FREQ=DAILY;BYMINUTE=", "FREQ=DAILY;BYMONTH=13",
    "FREQ=WEEKLY;BYDAY=XX", "FREQ=WEEKLY;BYDAY=NOTFR", "FREQ=WEEKLY;BYDAY=MO,",
    "FREQ=WEEKLY;BYHOUR=9", "FREQ=WEEKLY;BYDAY=FR;INTERVAL=2",
    "FREQ=MONTHLY", "FREQ=DAILY;BYSECOND=15", "FREQ=DAILY;BYHOUR=9;COUNT=2",
    "FREQ=MONTHLY;BYDAY=MO;BYSETPOS=-1", "FREQ=MONTHLY;BYDAY=-1FR",
    "FREQ=DAILY;UNTIL=20260231T090000Z", "FREQ=DAILY;UNTIL=garbage",
    "FREQ=DAILY;BYHOUR=9;BYHOUR=3"
])
func rruleRejectsFieldsThatWouldChangeTheSchedule(_ text: String) {
    #expect(RecurrenceRule(text) == nil)
}

@Test func rruleUsesMonthFiltersAndInclusiveUTCEndTime() throws {
    var cal = utc()
    cal.timeZone = TimeZone(identifier: "Europe/Zurich")!
    let rule = try #require(RecurrenceRule("FREQ=DAILY;BYMONTH=1,3;BYHOUR=9;UNTIL=20270302T080000Z"))
    #expect(rule.nextOccurrences(after: at(2027, 1, 30, 9, 0, cal), count: 4, calendar: cal) == [
        at(2027, 1, 31, 9, 0, cal), at(2027, 3, 1, 9, 0, cal), at(2027, 3, 2, 9, 0, cal)
    ])
}

@Test(arguments: ["20261202", "20261202T230000"])
func rruleResolvesFloatingEndDatesInTheSchedulesTimeZone(_ until: String) throws {
    var cal = utc()
    cal.timeZone = TimeZone(identifier: "Australia/Perth")!
    let rule = try #require(RecurrenceRule("FREQ=DAILY;BYHOUR=23;UNTIL=\(until)"))
    #expect(rule.nextOccurrences(after: at(2026, 12, 1, 23, 0, cal), count: 2, calendar: cal)
            == [at(2026, 12, 2, 23, 0, cal)])
}

@Test func rruleBiweeklyRunsUseTheConfiguredWeekStart() throws {
    let cal = utc()
    let body = "DTSTART:20261206T090000Z\nRRULE:FREQ=WEEKLY;INTERVAL=2;BYDAY=SU,MO"
    let mondayStart = try #require(RecurrenceRule(body))
    let sundayStart = try #require(RecurrenceRule(body + ";WKST=SU"))
    let first = at(2026, 12, 6, 9, 0, cal)
    #expect(mondayStart.next(after: first, calendar: cal) == at(2026, 12, 14, 9, 0, cal))
    #expect(sundayStart.next(after: first, calendar: cal) == at(2026, 12, 7, 9, 0, cal))
}

@Test func rruleMonthlyIntervalInheritsTheDayAndTimeOfTheStart() throws {
    let cal = utc()
    let rule = try #require(RecurrenceRule("DTSTART:20261231T170500Z\nRRULE:FREQ=MONTHLY;INTERVAL=2"))
    #expect(rule.nextOccurrences(after: at(2026, 12, 1, 0, 0, cal), count: 2, calendar: cal) == [
        at(2026, 12, 31, 17, 5, cal), at(2027, 8, 31, 17, 5, cal)
    ])
}

@Test func rruleEveryOtherMonthIncludesBothEndsOfTheSameMonth() throws {
    let cal = utc()
    let rule = try #require(RecurrenceRule("DTSTART:20261202T090000Z\nRRULE:FREQ=MONTHLY;INTERVAL=2;BYMONTHDAY=2,-1"))
    #expect(rule.nextOccurrences(after: at(2026, 12, 1, 0, 0, cal), count: 4, calendar: cal) == [
        at(2026, 12, 2, 9, 0, cal), at(2026, 12, 31, 9, 0, cal),
        at(2027, 2, 2, 9, 0, cal), at(2027, 2, 28, 9, 0, cal)
    ])
}

@Test func rruleDailyAndHourlyIntervalsStayOnLocalClockTimeThroughSpringForward() throws {
    var cal = utc()
    cal.timeZone = TimeZone(identifier: "America/New_York")!
    let daily = try #require(RecurrenceRule("FREQ=DAILY;INTERVAL=2;DTSTART=20260307T090000"))
    #expect(daily.next(after: at(2026, 3, 7, 9, 0, cal), calendar: cal) == at(2026, 3, 9, 9, 0, cal))
    let hourly = try #require(RecurrenceRule("FREQ=HOURLY;INTERVAL=2;DTSTART=20260307T220000"))
    #expect(hourly.nextOccurrences(after: at(2026, 3, 7, 22, 0, cal), count: 2, calendar: cal) == [
        at(2026, 3, 8, 0, 0, cal), at(2026, 3, 8, 4, 0, cal)
    ])
}

@Test func rruleDayIntervalsCountDatesAfterAMidnightClockChange() throws {
    let rule = try #require(RecurrenceRule("DTSTART;TZID=America/Sao_Paulo:20181104T090000\nRRULE:FREQ=DAILY;INTERVAL=2"))
    let cal = utc()
    #expect(rule.next(after: at(2018, 11, 4, 11, 0, cal), calendar: cal) == at(2018, 11, 6, 11, 0, cal))
}

@Test func rruleKeepsTheSearchHorizonWhenTheStartIsInTheFuture() throws {
    let rule = try #require(RecurrenceRule("DTSTART:20361201T090000Z\nRRULE:FREQ=DAILY"))
    #expect(rule.next(after: at(2026, 12, 1, 0, 0, utc()), calendar: utc()) == nil)
}

@Test func rruleUsesGregorianDatesInTheSelectedTimeZone() throws {
    var cal = Calendar(identifier: .buddhist)
    cal.timeZone = TimeZone(identifier: "Australia/Perth")!
    let rule = try #require(RecurrenceRule("FREQ=DAILY;BYHOUR=9;UNTIL=20261202"))
    let expected = at(2026, 12, 2, 1, 0, utc())
    #expect(rule.nextOccurrences(after: expected.addingTimeInterval(-1), count: 2, calendar: cal) == [expected])
}
