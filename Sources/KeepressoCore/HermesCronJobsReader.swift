import Foundation

/// Discovers Hermes Agent's local cron jobs so Keepresso can wake for them.
/// Each Hermes profile keeps its jobs in one JSON file:
///
///     ~/.hermes/cron/jobs.json                    (default profile)
///     ~/.hermes/profiles/<name>/cron/jobs.json    (named profiles)
///     { "jobs": [
///         { "id": "b90ea303d9e4", "name": "Morning briefing",
///           "schedule": { "kind": "cron", "expr": "0 8 * * *" },
///           "enabled": true, "state": "scheduled",
///           "next_run_at": "2026-12-03T08:00:00+08:00",
///           "repeat": { "times": null, "completed": 0 },
///           "prompt": "…" } ] }
///
/// Kinds: `cron` (wall clock in the job's `timezone`, else the profile's
/// `timezone` from `config.yaml`, else this Mac's), `interval` (every N minutes,
/// anchored on Hermes' own `next_run_at`), and `once`, which is skipped like
/// tokenstat's one-off jobs. Only the id, name, schedule, state, and run times
/// are read. The prompt is never decoded or retained.
public struct HermesCronJobsReader: LocalAutomationReading {
    /// One Hermes profile's files. `name` is `nil` for the default profile.
    public struct Profile: Sendable {
        public var name: String?
        public var jobs: Data?
        public var config: String?

        public init(name: String?, jobs: Data?, config: String?) {
            self.name = name
            self.jobs = jobs
            self.config = config
        }
    }

    private let loadProfiles: @Sendable () -> [Profile]

    public init(loadProfiles: @escaping @Sendable () -> [Profile]) {
        self.loadProfiles = loadProfiles
    }

    public func automations() -> [ScheduledAutomation] {
        var byID: [String: ScheduledAutomation] = [:]
        for profile in loadProfiles() {
            guard let data = profile.jobs,
                  let file = try? JSONDecoder().decode(File.self, from: data) else { continue }
            let profileZone = profile.config.flatMap(Self.configuredTimeZone)
            for job in file.jobs {
                guard let automation = Self.automation(for: job, profile: profile.name, profileZone: profileZone)
                else { continue }
                byID[automation.id] = automation
            }
        }
        return byID.values.sorted {
            switch $0.name.localizedCaseInsensitiveCompare($1.name) {
            case .orderedAscending:  return true
            case .orderedDescending: return false
            case .orderedSame:       return $0.id < $1.id
            }
        }
    }

    static func automation(for job: Job, profile: String?, profileZone: TimeZone?) -> ScheduledAutomation? {
        if job.state == "completed" { return nil }
        if let times = job.repeatTimes, times > 0, job.repeatCompleted >= times { return nil }
        guard let recurrence = recurrence(for: job, profileZone: profileZone) else { return nil }
        let base = job.name.isEmpty ? job.id : job.name
        return ScheduledAutomation(
            source: .hermes,
            key: profile.map { "\($0)/\(job.id)" } ?? job.id,
            name: profile.map { "\(base) (\($0))" } ?? base,
            recurrence: recurrence,
            enabled: job.enabled && job.state != "paused"
        )
    }

    static func recurrence(for job: Job, profileZone: TimeZone?) -> Recurrence? {
        switch job.kind {
        case "cron":
            guard let expr = job.expr.flatMap(normalizedCron) else { return nil }
            let zone = job.timeZone.flatMap(TimeZone.init(identifier:)) ?? profileZone
            return CronExpression(expr, timeZone: zone, dayMatching: .croniter).map(Recurrence.cron)
        case "interval":
            guard let minutes = job.minutes, minutes >= 1, minutes <= 525_600 else { return nil }
            let every = TimeInterval(minutes * 60)
            let anchor = job.nextRunAt.flatMap(parseDate)
                ?? job.lastRunAt.flatMap(parseDate)?.addingTimeInterval(every)
            return anchor.map { .interval(every: every, anchor: $0) }
        default:
            return nil
        }
    }

    private static let macros = [
        "@yearly": "0 0 1 1 *", "@annually": "0 0 1 1 *", "@monthly": "0 0 1 * *",
        "@weekly": "0 0 * * 0", "@daily": "0 0 * * *", "@midnight": "0 0 * * *", "@hourly": "0 * * * *",
    ]
    private static let monthNames = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
    private static let dayNames = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"]

    /// Hermes evaluates cron with croniter, which also takes `@daily`-style
    /// macros and English month and weekday names. Rewrite those into the
    /// numeric form ``CronExpression`` speaks. Anything else passes through and
    /// is rejected there if unsupported.
    static func normalizedCron(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if trimmed.hasPrefix("@") { return macros[trimmed] }
        var fields = trimmed.split(whereSeparator: \.isWhitespace).map(String.init)
        guard fields.count == 5 else { return nil }
        fields[3] = replacingNames(in: fields[3], names: monthNames, offset: 1)
        fields[4] = replacingNames(in: fields[4], names: dayNames, offset: 0)
        return fields.joined(separator: " ")
    }

    private static func replacingNames(in field: String, names: [String], offset: Int) -> String {
        var result = field
        for (index, name) in names.enumerated() {
            result = result.replacingOccurrences(of: name, with: String(index + offset))
        }
        return result
    }

    /// The profile's top-level `timezone:` from `config.yaml`, the zone Hermes
    /// evaluates cron in when a job pins none.
    static func configuredTimeZone(_ config: String) -> TimeZone? {
        for line in config.split(whereSeparator: \.isNewline) {
            guard line.hasPrefix("timezone:") else { continue }
            var value = line.dropFirst("timezone:".count)
            if let hash = value.firstIndex(of: "#") { value = value[..<hash] }
            let name = value.trimmingCharacters(in: CharacterSet.whitespaces.union(CharacterSet(charactersIn: "\"'")))
            return name.isEmpty ? nil : TimeZone(identifier: name)
        }
        return nil
    }

    static func parseDate(_ text: String) -> Date? {
        let plain = ISO8601DateFormatter()
        if let date = plain.date(from: text) { return date }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return fractional.date(from: text)
    }

    struct File: Decodable {
        let jobs: [Job]

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            var jobs: [Job] = []
            if var array = try? c.nestedUnkeyedContainer(forKey: .jobs) {
                while !array.isAtEnd {
                    let before = array.currentIndex
                    if let job = try? array.decode(Job.self) {
                        jobs.append(job)
                    } else {
                        _ = try? array.decode(Discarded.self)
                    }
                    if array.currentIndex == before { break }
                }
            }
            self.jobs = jobs
        }

        private enum CodingKeys: String, CodingKey { case jobs }
    }

    struct Job: Decodable {
        let id: String
        let name: String
        let enabled: Bool
        let state: String?
        let kind: String?
        let expr: String?
        let minutes: Int?
        let timeZone: String?
        let nextRunAt: String?
        let lastRunAt: String?
        let repeatTimes: Int?
        let repeatCompleted: Int

        private enum CodingKeys: String, CodingKey {
            case id, name, enabled, state, schedule, timezone, repeatInfo = "repeat"
            case nextRunAt = "next_run_at", lastRunAt = "last_run_at"
        }

        private enum ScheduleKeys: String, CodingKey { case kind, expr, minutes }
        private enum RepeatKeys: String, CodingKey { case times, completed }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            id = try c.decode(String.self, forKey: .id)
            guard !id.isEmpty else {
                throw DecodingError.dataCorruptedError(forKey: .id, in: c, debugDescription: "empty id")
            }
            name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? ""
            enabled = (try? c.decodeIfPresent(Bool.self, forKey: .enabled)) ?? true
            state = try? c.decodeIfPresent(String.self, forKey: .state)
            timeZone = try? c.decodeIfPresent(String.self, forKey: .timezone)
            nextRunAt = try? c.decodeIfPresent(String.self, forKey: .nextRunAt)
            lastRunAt = try? c.decodeIfPresent(String.self, forKey: .lastRunAt)
            let schedule = try? c.nestedContainer(keyedBy: ScheduleKeys.self, forKey: .schedule)
            kind = (try? schedule?.decodeIfPresent(String.self, forKey: .kind)) ?? nil
            expr = (try? schedule?.decodeIfPresent(String.self, forKey: .expr)) ?? nil
            minutes = (try? schedule?.decodeIfPresent(Int.self, forKey: .minutes)) ?? nil
            let repeatInfo = try? c.nestedContainer(keyedBy: RepeatKeys.self, forKey: .repeatInfo)
            repeatTimes = (try? repeatInfo?.decodeIfPresent(Int.self, forKey: .times)) ?? nil
            repeatCompleted = ((try? repeatInfo?.decodeIfPresent(Int.self, forKey: .completed)) ?? nil) ?? 0
        }
    }

    private struct Discarded: Decodable {
        init(from decoder: Decoder) throws {}
    }
}

public extension HermesCronJobsReader {
    /// Reads the default profile at the Hermes root and every named profile
    /// under `profiles/`. When `HERMES_HOME` points at a named profile, the
    /// root is the folder above `profiles/`, as Hermes itself resolves it.
    static func real(
        home: String = NSHomeDirectory(),
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> HermesCronJobsReader {
        var root = URL(fileURLWithPath: HermesHooks.hermesHome(home: home, environment: environment), isDirectory: true)
        if root.deletingLastPathComponent().lastPathComponent == "profiles" {
            root = root.deletingLastPathComponent().deletingLastPathComponent()
        }
        return HermesCronJobsReader {
            func load(_ name: String?, at dir: URL) -> Profile {
                Profile(
                    name: name,
                    jobs: try? Data(contentsOf: dir.appendingPathComponent("cron/jobs.json")),
                    config: try? String(contentsOf: dir.appendingPathComponent("config.yaml"), encoding: .utf8)
                )
            }
            var profiles = [load(nil, at: root)]
            let profilesDir = root.appendingPathComponent("profiles", isDirectory: true)
            let names = (try? FileManager.default.contentsOfDirectory(atPath: profilesDir.path)) ?? []
            for name in names.sorted() where !name.hasPrefix(".") {
                profiles.append(load(name, at: profilesDir.appendingPathComponent(name, isDirectory: true)))
            }
            return profiles
        }
    }
}
