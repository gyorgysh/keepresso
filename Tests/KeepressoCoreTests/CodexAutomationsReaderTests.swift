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

private func reader(_ tomls: String...) -> CodexAutomationsReader {
    CodexAutomationsReader { tomls }
}

private let weeklyReviewTOML = """
version = 1
id = "weekly-review"
kind = "cron"
name = "Weekly review"
prompt = "Review what I worked on this week and draft a short status update."
status = "ACTIVE"
rrule = "RRULE:FREQ=WEEKLY;BYHOUR=16;BYMINUTE=0;BYDAY=FR"
model = "gpt-5.5"
reasoning_effort = "low"
execution_environment = "local"
target = { type = "projectless" }
cwds = ["~"]
created_at = 1784889527597
updated_at = 1784889527597
"""

@Test func codexReaderParsesTheRealAutomationToml() {
    let all = reader(weeklyReviewTOML).automations()
    #expect(all.count == 1)
    let a = all[0]
    #expect(a.source == .codex)
    #expect(a.key == "weekly-review")
    #expect(a.name == "Weekly review")
    #expect(a.enabled)
    #expect(a.id == "codex:weekly-review")
    let cal = utc()
    #expect(a.recurrence.nextOccurrences(after: at(2026, 1, 1, 0, 0, cal), count: 1, calendar: cal)
            == [at(2026, 1, 2, 16, 0, cal)])
}

@Test func codexReaderSkipsCloudAutomations() {
    let cloud = """
    id = "nightly"
    name = "Nightly"
    status = "ACTIVE"
    rrule = "RRULE:FREQ=DAILY;BYHOUR=2;BYMINUTE=0"
    execution_environment = "cloud"
    """
    #expect(reader(cloud).automations().isEmpty)
}

@Test func codexMonthlyWakePlanIncludesTheLastDayOfTheMonth() {
    let toml = """
    id = "monthly-repro"
    kind = "heartbeat"
    status = "ACTIVE"
    rrule = "FREQ=MONTHLY;BYMONTHDAY=6,8,-1;BYHOUR=17;BYMINUTE=0;BYSECOND=0"
    """
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "Europe/Zurich")!
    let plan = AutomationWakePlan.upcomingOccurrences(
        reader(toml).automations(), after: at(2026, 12, 8, 18, 0, cal),
        within: 90 * 86400, leadTime: 300, calendar: cal
    )
    #expect(plan.map(\.runTime) == [
        at(2026, 12, 31, 17, 0, cal), at(2027, 1, 6, 17, 0, cal), at(2027, 1, 8, 17, 0, cal)
    ])
    #expect(plan.first?.wakeTime == at(2026, 12, 31, 16, 55, cal))
}

@Test func codexReaderMarksPausedAutomationsDisabled() {
    let paused = """
    id = "audit"
    name = "Audit"
    status = "PAUSED"
    rrule = "RRULE:FREQ=DAILY;BYHOUR=3;BYMINUTE=0"
    execution_environment = "local"
    """
    let a = reader(paused).automations()
    #expect(a.count == 1)
    #expect(a[0].enabled == false)
}

@Test func codexReaderSkipsAutomationsWithoutAParseableSchedule() {
    let noRule = """
    id = "manual"
    name = "Manual"
    status = "ACTIVE"
    execution_environment = "local"
    """
    #expect(reader(noRule).automations().isEmpty)
}

@Test func codexTOMLParserReadsScalarsAndIgnoresTablesAndArrays() {
    let fields = CodexAutomationsReader.parseTOML(weeklyReviewTOML)
    #expect(fields["id"] == "weekly-review")
    #expect(fields["name"] == "Weekly review")
    #expect(fields["execution_environment"] == "local")
    #expect(fields["rrule"] == "RRULE:FREQ=WEEKLY;BYHOUR=16;BYMINUTE=0;BYDAY=FR")
    #expect(fields["target"] == nil)
    #expect(fields["cwds"] == nil)
}

@Test func codexReaderUsesTheExplicitStartForBiweeklyRuns() throws {
    let toml = #"""
    id = "biweekly"
    rrule = "DTSTART;TZID=Europe/Zurich:20261016T090000\nRRULE:FREQ=WEEKLY;INTERVAL=2"
    """#
    let cal = utc()
    let automation = try #require(reader(toml).automations().first)
    #expect(automation.recurrence.nextOccurrences(after: at(2026, 10, 1, 0, 0, cal), count: 3, calendar: cal) == [
        at(2026, 10, 16, 7, 0, cal), at(2026, 10, 30, 8, 0, cal), at(2026, 11, 13, 8, 0, cal)
    ])
}

@Test func codexReaderKeepsOtherSchedulesWhenOneRuleIsUnsupported() {
    let bad = """
    id = "unanchored"
    rrule = "FREQ=WEEKLY;BYDAY=FR;INTERVAL=2"
    created_at = 1784889527597
    """
    #expect(reader(bad, weeklyReviewTOML).automations().map(\.key) == ["weekly-review"])
}
