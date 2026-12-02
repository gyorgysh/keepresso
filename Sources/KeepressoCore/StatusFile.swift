import Foundation

/// A machine-readable mirror of the session state, written by the app to
/// `~/Library/Application Support/Keepresso/status.json` whenever the state
/// changes, so `keepresso status` can answer from outside the process.
///
/// The App Group is Team-ID-scoped and sandbox-signed, so a plain file is the
/// channel a separately invoked CLI can always read. The snapshot carries the
/// writer's pid: readers use `kill(pid, 0)` to tell a live state from one left
/// behind by a crash.
public struct StatusSnapshot: Codable, Equatable, Sendable {
    public var isActive: Bool
    /// When a timed session ends, or `nil` for indefinite/trigger-held ones.
    public var endsAt: Date?
    public var triggersEnabled: Bool
    public var triggersPaused: Bool
    /// The writing app's marketing version, for support and mismatch checks.
    public var appVersion: String?
    /// The writing app's process id.
    public var pid: Int32
    public var writtenAt: Date
    /// Ids of the automation leases counting as demand, the acquire
    /// acknowledgment channel. Optional: files written by older apps lack it,
    /// which acquire treats as "app too old to grant leases".
    public var leaseIDs: [String]?
    /// Whether the lease API preference is on, so a refused acquire can tell
    /// "disabled" from "not acknowledged yet".
    public var leasesEnabled: Bool?
    /// The last automation wake request the app processed and how it ended,
    /// the acknowledgment channel for `keepresso wake set` / `clear`.
    public var lastWakeRequestId: String?
    public var lastWakeRequestOutcome: String?
    /// The shape version of this file. Absent in files from older apps
    /// (version 1). Every later version only adds fields.
    public var schemaVersion: Int?
    /// The running session, or `nil` while idle (and in older files).
    public var session: StatusSessionInfo?
    /// `manual` or `automatic`, see ``KeepressoMode``. A string, not the
    /// enum, so a value added later never breaks an older reader's decode.
    public var mode: String?
    /// Safety pauses and the thermal guard, see ``StatusSafetyInfo``.
    public var safety: StatusSafetyInfo?
    /// What outside tools are allowed to do right now.
    public var capabilities: StatusCapabilities?
    /// The last control request (mode, start, stop) the app processed and
    /// how it ended, the acknowledgment channel for `keepresso mode` and the
    /// MCP control tools.
    public var lastControlRequestId: String?
    public var lastControlRequestOutcome: String?

    public init(
        isActive: Bool,
        endsAt: Date? = nil,
        triggersEnabled: Bool = false,
        triggersPaused: Bool = false,
        appVersion: String? = nil,
        pid: Int32,
        writtenAt: Date,
        leaseIDs: [String]? = nil,
        leasesEnabled: Bool? = nil,
        lastWakeRequestId: String? = nil,
        lastWakeRequestOutcome: String? = nil,
        schemaVersion: Int? = nil,
        session: StatusSessionInfo? = nil,
        mode: String? = nil,
        safety: StatusSafetyInfo? = nil,
        capabilities: StatusCapabilities? = nil,
        lastControlRequestId: String? = nil,
        lastControlRequestOutcome: String? = nil
    ) {
        self.isActive = isActive
        self.endsAt = endsAt
        self.triggersEnabled = triggersEnabled
        self.triggersPaused = triggersPaused
        self.appVersion = appVersion
        self.pid = pid
        self.writtenAt = writtenAt
        self.leaseIDs = leaseIDs
        self.leasesEnabled = leasesEnabled
        self.lastWakeRequestId = lastWakeRequestId
        self.lastWakeRequestOutcome = lastWakeRequestOutcome
        self.schemaVersion = schemaVersion
        self.session = session
        self.mode = mode
        self.safety = safety
        self.capabilities = capabilities
        self.lastControlRequestId = lastControlRequestId
        self.lastControlRequestOutcome = lastControlRequestOutcome
    }

    /// The version this build writes.
    public static let currentSchemaVersion = 2
}

/// The running session in `status.json`. Only fields that change when the
/// session itself changes, so the file is not rewritten on a timer.
public struct StatusSessionInfo: Codable, Equatable, Sendable {
    /// `manual`, `automatic`, or `lease`, see ``SessionOwner``.
    public var owner: String
    public var startedAt: Date?
    /// The user's labels for the trigger rules holding an automatic session.
    /// Labels only, never the readings behind them.
    public var holdingRules: [String]?

    public init(owner: String, startedAt: Date?, holdingRules: [String]? = nil) {
        self.owner = owner
        self.startedAt = startedAt
        self.holdingRules = holdingRules
    }
}

/// Safety state in `status.json`.
public struct StatusSafetyInfo: Codable, Equatable, Sendable {
    /// `battery` or `thermal` while a safety pause stops brewing, else nil.
    public var pausedBy: String?
    /// `clear`, `fansBoosted`, or `stopped` while the thermal safety net is
    /// on, nil while it is off.
    public var thermalGuardStage: String?

    public init(pausedBy: String? = nil, thermalGuardStage: String? = nil) {
        self.pausedBy = pausedBy
        self.thermalGuardStage = thermalGuardStage
    }
}

/// The Automation access preferences, so a client knows what it may do
/// without trying.
public struct StatusCapabilities: Codable, Equatable, Sendable {
    /// Start, stop, toggle, and mode changes from URLs, the CLI, MCP, and
    /// Shortcuts.
    public var control: Bool
    public var leases: Bool
    public var wakeSchedule: Bool

    public init(control: Bool, leases: Bool, wakeSchedule: Bool) {
        self.control = control
        self.leases = leases
        self.wakeSchedule = wakeSchedule
    }
}

/// What `keepresso status --json` and the MCP `get_status` tool print: the
/// app's snapshot plus readings the caller takes itself at call time. The
/// `appRunning` and `status` keys are the original contract and never change
/// meaning. Later additions only add keys.
public struct StatusReport: Codable, Sendable {
    public var appRunning: Bool
    public var status: StatusSnapshot
    /// Live readings, nil when the caller did not take them.
    public var system: SystemReadings?

    public init(appRunning: Bool, status: StatusSnapshot, system: SystemReadings? = nil) {
        self.appRunning = appRunning
        self.status = status
        self.system = system
    }
}

/// Reads and writes the status snapshot. Dates are ISO 8601 so the JSON stays
/// friendly to scripts (`jq .endsAt`), not just to this decoder.
public enum StatusFile {
    public static func defaultURL(fileManager: FileManager = .default) -> URL {
        fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Keepresso", isDirectory: true)
            .appendingPathComponent("status.json")
    }

    /// Atomic best-effort write, creating the folder on first use. Errors are
    /// swallowed on purpose: status is advisory and must never break a tick.
    public static func write(_ snapshot: StatusSnapshot, to url: URL = defaultURL()) {
        guard let data = try? encoder.encode(snapshot) else { return }
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }

    public static func read(from url: URL = defaultURL()) -> StatusSnapshot? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? decoder.decode(StatusSnapshot.self, from: data)
    }

    private static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
