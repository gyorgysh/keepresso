import Testing
import Foundation
@testable import KeepressoCore

private func zoned(_ id: String) -> Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: id)!
    return c
}

private func at(_ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int, _ cal: Calendar) -> Date {
    cal.date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi))!
}

private func job(_ id: String, name: String = "Job", schedule: String, extra: String = "") -> String {
    """
    { "id": "\(id)", "name": "\(name)", "prompt": "secret prompt text",
      "schedule": \(schedule), "enabled": true, "state": "scheduled",
      "repeat": { "times": null, "completed": 0 }\(extra) }
    """
}

private func jobs(_ items: String...) -> Data {
    Data("{ \"jobs\": [\(items.joined(separator: ","))] }".utf8)
}

private func reader(_ profiles: HermesCronJobsReader.Profile...) -> HermesCronJobsReader {
    HermesCronJobsReader { profiles }
}

@Test func hermesReadsCronJobsInTheProfileTimeZone() throws {
    let data = jobs(job("b90ea303d9e4", name: "Morning briefing", schedule: #"{ "kind": "cron", "expr": "0 8 * * *" }"#))
    let config = "model: x\ntimezone: \"Asia/Singapore\"  # pinned\n"
    let automation = try #require(reader(.init(name: nil, jobs: data, config: config)).automations().first)
    #expect(automation.id == "hermes:b90ea303d9e4")
    #expect(automation.name == "Morning briefing")
    #expect(automation.enabled)
    let sg = zoned("Asia/Singapore")
    #expect(automation.recurrence.nextOccurrences(after: at(2026, 12, 2, 9, 0, sg), count: 2, calendar: zoned("Europe/Zurich"))
            == [at(2026, 12, 3, 8, 0, sg), at(2026, 12, 4, 8, 0, sg)])
}

@Test func hermesJobTimeZoneOverridesTheProfileAndFallsBackToTheCaller() throws {
    let pinned = job("a", schedule: #"{ "kind": "cron", "expr": "30 21 * * *" }"#, extra: #", "timezone": "America/New_York""#)
    let local = job("b", schedule: #"{ "kind": "cron", "expr": "30 21 * * *" }"#)
    let found = reader(.init(name: nil, jobs: jobs(pinned, local), config: nil)).automations()
    let byKey = Dictionary(uniqueKeysWithValues: found.map { ($0.key, $0) })
    let zurich = zoned("Europe/Zurich"), ny = zoned("America/New_York")
    let start = at(2026, 12, 2, 0, 0, zurich)
    #expect(byKey["a"]?.recurrence.nextOccurrences(after: start, count: 1, calendar: zurich) == [at(2026, 12, 1, 21, 30, ny)])
    #expect(byKey["b"]?.recurrence.nextOccurrences(after: start, count: 1, calendar: zurich) == [at(2026, 12, 2, 21, 30, zurich)])
}

@Test func hermesNamesAndKeysJobsFromNamedProfiles() {
    let data = jobs(job("x1", name: "Digest", schedule: #"{ "kind": "cron", "expr": "0 18 * * 1-5" }"#))
    let found = reader(
        .init(name: nil, jobs: data, config: nil),
        .init(name: "work", jobs: data, config: nil),
        .init(name: "empty", jobs: nil, config: nil)
    ).automations()
    #expect(Set(found.map(\.id)) == ["hermes:x1", "hermes:work/x1"])
    #expect(Set(found.map(\.name)) == ["Digest", "Digest (work)"])
}

@Test func hermesMarksPausedJobsDisabledAndDropsFinishedOnes() {
    let paused = job("p", schedule: #"{ "kind": "cron", "expr": "0 9 * * *" }"#)
        .replacingOccurrences(of: #""state": "scheduled""#, with: #""state": "paused""#)
    let off = job("o", schedule: #"{ "kind": "cron", "expr": "0 9 * * *" }"#)
        .replacingOccurrences(of: #""enabled": true"#, with: #""enabled": false"#)
    let done = job("d", schedule: #"{ "kind": "cron", "expr": "0 9 * * *" }"#)
        .replacingOccurrences(of: #""state": "scheduled""#, with: #""state": "completed""#)
    let used = job("u", schedule: #"{ "kind": "cron", "expr": "0 9 * * *" }"#)
        .replacingOccurrences(of: #""times": null, "completed": 0"#, with: #""times": 2, "completed": 2"#)
    let found = reader(.init(name: nil, jobs: jobs(paused, off, done, used), config: nil)).automations()
    #expect(Set(found.map(\.key)) == ["p", "o"])
    #expect(found.allSatisfy { !$0.enabled })
}

@Test func hermesAnchorsIntervalJobsOnTheStoredNextRun() throws {
    let interval = job("i", schedule: #"{ "kind": "interval", "minutes": 90, "display": "every 90m" }"#,
                       extra: #", "next_run_at": "2026-12-03T08:00:00+08:00""#)
    let fallback = job("f", schedule: #"{ "kind": "interval", "minutes": 30 }"#,
                       extra: #", "next_run_at": null, "last_run_at": "2026-12-02T18:53:06.788474+08:00""#)
    let unanchored = job("n", schedule: #"{ "kind": "interval", "minutes": 30 }"#)
    let found = reader(.init(name: nil, jobs: jobs(interval, fallback, unanchored), config: nil)).automations()
    let byKey = Dictionary(uniqueKeysWithValues: found.map { ($0.key, $0) })
    #expect(byKey["n"] == nil)
    let utc = zoned("UTC")
    #expect(byKey["i"]?.recurrence.nextOccurrences(after: at(2026, 12, 2, 0, 0, utc), count: 2, calendar: utc)
            == [at(2026, 12, 3, 0, 0, utc), at(2026, 12, 3, 1, 30, utc)])
    let last = try #require(HermesCronJobsReader.parseDate("2026-12-02T18:53:06.788474+08:00"))
    #expect(byKey["f"]?.recurrence.nextOccurrences(after: last, count: 1, calendar: utc) == [last.addingTimeInterval(1800)])
}

@Test func hermesSkipsOneShotAndUnsupportedSchedulesButKeepsTheRest() {
    let once = job("once", schedule: #"{ "kind": "once", "run_at": "2026-12-03T08:00:00+08:00" }"#)
    let seconds = job("sec", schedule: #"{ "kind": "cron", "expr": "0 0 8 * * *" }"#)
    let lastDay = job("l", schedule: #"{ "kind": "cron", "expr": "0 8 L * *" }"#)
    let good = job("g", schedule: #"{ "kind": "cron", "expr": "0 8 * * *" }"#)
    let data = Data("{ \"jobs\": [\(once), \(seconds), \(lastDay), 42, {\"name\": \"no id\"}, \(good)] }".utf8)
    #expect(reader(.init(name: nil, jobs: data, config: nil)).automations().map(\.key) == ["g"])
}

@Test func hermesUnderstandsCroniterMacrosAndNames() {
    #expect(HermesCronJobsReader.normalizedCron("@daily") == "0 0 * * *")
    #expect(HermesCronJobsReader.normalizedCron("@Weekly") == "0 0 * * 0")
    #expect(HermesCronJobsReader.normalizedCron("@reboot") == nil)
    #expect(HermesCronJobsReader.normalizedCron("0 9 * JAN,Dec MON-FRI") == "0 9 * 1,12 1-5")
    #expect(HermesCronJobsReader.normalizedCron("0 9 * * sun") == "0 9 * * 0")
}

@Test func hermesReadsOnlyATopLevelTimeZone() {
    #expect(HermesCronJobsReader.configuredTimeZone("timezone: Europe/Zurich") == TimeZone(identifier: "Europe/Zurich"))
    #expect(HermesCronJobsReader.configuredTimeZone("display:\n  timezone: Asia/Tokyo\n") == nil)
    #expect(HermesCronJobsReader.configuredTimeZone("timezone: ''\n") == nil)
    #expect(HermesCronJobsReader.configuredTimeZone("timezone: Not/AZone") == nil)
}

@Test func hermesIgnoresMissingOrCorruptFiles() {
    #expect(reader(.init(name: nil, jobs: nil, config: nil)).automations().isEmpty)
    #expect(reader(.init(name: nil, jobs: Data("not json".utf8), config: nil)).automations().isEmpty)
}

@Test func hermesRealReaderFindsTheRootAboveANamedProfileHome() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let work = root.appendingPathComponent("profiles/work", isDirectory: true)
    try FileManager.default.createDirectory(at: root.appendingPathComponent("cron"), withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: work.appendingPathComponent("cron"), withIntermediateDirectories: true)
    let data = jobs(job("j", schedule: #"{ "kind": "cron", "expr": "0 8 * * *" }"#))
    try data.write(to: root.appendingPathComponent("cron/jobs.json"))
    try data.write(to: work.appendingPathComponent("cron/jobs.json"))
    for home in [root.path, work.path] {
        let found = HermesCronJobsReader.real(home: "/nonexistent", environment: ["HERMES_HOME": home]).automations()
        #expect(Set(found.map(\.key)) == ["j", "work/j"])
    }
}

@Test func hermesCombinesSteppedDayFieldsTheWayCroniterDoes() throws {
    let utc = zoned("UTC")
    let start = at(2026, 12, 1, 12, 0, utc)
    let data = jobs(
        job("odd", schedule: #"{ "kind": "cron", "expr": "0 9 */2 * 1" }"#),
        job("all", schedule: #"{ "kind": "cron", "expr": "0 9 */1 * mon" }"#)
    )
    let byKey = Dictionary(uniqueKeysWithValues: reader(.init(name: nil, jobs: data, config: nil)).automations().map { ($0.key, $0) })
    #expect(byKey["odd"]?.recurrence.nextOccurrences(after: start, count: 3, calendar: utc)
            == [at(2026, 12, 3, 9, 0, utc), at(2026, 12, 5, 9, 0, utc), at(2026, 12, 7, 9, 0, utc)])
    #expect(byKey["all"]?.recurrence.nextOccurrences(after: start, count: 3, calendar: utc)
            == [at(2026, 12, 2, 9, 0, utc), at(2026, 12, 3, 9, 0, utc), at(2026, 12, 4, 9, 0, utc)])
}

@Test func hermesOrdersSameNamedJobsStably() {
    let data = jobs(job("b", name: "Same", schedule: #"{ "kind": "cron", "expr": "0 9 * * *" }"#),
                    job("a", name: "Same", schedule: #"{ "kind": "cron", "expr": "0 9 * * *" }"#))
    #expect(reader(.init(name: nil, jobs: data, config: nil)).automations().map(\.key) == ["a", "b"])
}
