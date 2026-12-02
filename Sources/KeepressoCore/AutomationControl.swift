import Foundation

/// Whether Keepresso follows the user's trigger rules (Automatic) or only
/// what the user starts and stops (Manual). Automatic needs triggers to be
/// enabled; with triggers off the app is always Manual.
public enum KeepressoMode: String, Codable, Sendable, CaseIterable {
    case manual
    case automatic

    /// The mode the app is in for a given trigger configuration, the same rule
    /// the menu's Automatic / Manual switch shows.
    public static func current(triggersEnabled: Bool, triggersPaused: Bool) -> KeepressoMode {
        triggersEnabled && !triggersPaused ? .automatic : .manual
    }
}

/// What is keeping the current session alive, as reported in status.
public enum SessionOwner: String, Codable, Sendable {
    /// Started from the menu, a widget, a shortcut, or a command.
    case manual
    /// Held by the user's trigger rules.
    case automatic
    /// Held only by automation leases.
    case lease
}

/// One control action asked for by an outside tool through the CLI or the MCP
/// server. Same transport as wake requests: a validated file plus the
/// `keepresso://sync-leases` doorbell, acknowledged in `status.json`. The app
/// honors it only while "Allow apps and scripts to control Keepresso" is on.
public struct AutomationControlRequest: Codable, Equatable, Sendable {
    public enum Action: String, Codable, Sendable {
        case setMode
        case start
        case stop
    }

    /// Caller-supplied UUID; the acknowledgment key in `status.json`.
    public var requestId: String
    public var action: Action
    /// The wanted mode, for ``Action/setMode``.
    public var mode: KeepressoMode?
    /// Session length in minutes for ``Action/start``; nil keeps awake
    /// indefinitely.
    public var minutes: Double?
    public var requestedAt: Date

    public init(
        requestId: String,
        action: Action,
        mode: KeepressoMode? = nil,
        minutes: Double? = nil,
        requestedAt: Date
    ) {
        self.requestId = requestId
        self.action = action
        self.mode = mode
        self.minutes = minutes
        self.requestedAt = requestedAt
    }
}

/// How one control request ended, stamped into `status.json`.
public enum AutomationControlOutcome: String, Codable, Sendable {
    /// The change was made.
    case applied
    /// Already in the requested state; nothing changed.
    case noChange
    /// "Allow apps and scripts to control Keepresso" is off.
    case disabled
    /// Automatic was asked for, but trigger automation is turned off.
    case triggersOff
    /// A start was asked for while a battery or thermal pause holds.
    case safetyPaused
    /// The request failed validation.
    case invalid
}

/// Pure decision for a control request, so the rules are unit-tested without
/// the app. The app applies the returned effect with its existing methods.
public enum AutomationControl {
    /// The app state a decision depends on.
    public struct Context: Equatable, Sendable {
        public var controlEnabled: Bool
        public var triggersEnabled: Bool
        public var triggersPaused: Bool
        public var isActive: Bool
        public var safetyPaused: Bool

        public init(
            controlEnabled: Bool,
            triggersEnabled: Bool,
            triggersPaused: Bool,
            isActive: Bool,
            safetyPaused: Bool
        ) {
            self.controlEnabled = controlEnabled
            self.triggersEnabled = triggersEnabled
            self.triggersPaused = triggersPaused
            self.isActive = isActive
            self.safetyPaused = safetyPaused
        }
    }

    public enum Effect: Equatable, Sendable {
        case none
        /// Switch to Manual (the app's trigger pause).
        case pauseTriggers
        /// Switch to Automatic (resume the user's trigger rules).
        case resumeTriggers
        case start(SessionMode)
        case stop
    }

    /// The longest timed session a request may ask for, matching the URL
    /// scheme and the CLI.
    public static var maxMinutes: Double { SessionMode.maxTimedMinutes }

    /// How old a request may be when the app reads it. Clients give up after
    /// ``LeaseClient/ackTimeout`` and withdraw their request, so anything
    /// older was left behind by a client that died, and acting on it later
    /// would surprise the user.
    public static let maxRequestAge: TimeInterval = 60

    public static func decide(
        _ request: AutomationControlRequest,
        context: Context,
        now: Date
    ) -> (outcome: AutomationControlOutcome, effect: Effect) {
        guard AutomationLease.canonicalId(request.requestId) != nil else {
            return (.invalid, .none)
        }
        guard abs(now.timeIntervalSince(request.requestedAt)) <= maxRequestAge else {
            return (.invalid, .none)
        }
        guard context.controlEnabled else { return (.disabled, .none) }
        switch request.action {
        case .setMode:
            guard let mode = request.mode else { return (.invalid, .none) }
            return decideMode(mode, context: context)
        case .start:
            let mode: SessionMode
            if let minutes = request.minutes {
                guard minutes > 0, minutes <= maxMinutes else { return (.invalid, .none) }
                mode = .timed(duration: minutes * 60)
            } else {
                mode = .indefinite
            }
            guard !context.safetyPaused else { return (.safetyPaused, .none) }
            return (.applied, .start(mode))
        case .stop:
            return context.isActive ? (.applied, .stop) : (.noChange, .none)
        }
    }

    /// The rule for a mode change on its own, shared with the
    /// `keepresso://mode` URL. Switching mode never overrides a safety pause:
    /// the session controller keeps enforcing it whichever mode is active.
    public static func decideMode(
        _ mode: KeepressoMode,
        context: Context
    ) -> (outcome: AutomationControlOutcome, effect: Effect) {
        guard context.controlEnabled else { return (.disabled, .none) }
        let current = KeepressoMode.current(
            triggersEnabled: context.triggersEnabled, triggersPaused: context.triggersPaused)
        switch mode {
        case .automatic:
            guard context.triggersEnabled else { return (.triggersOff, .none) }
            return current == .automatic ? (.noChange, .none) : (.applied, .resumeTriggers)
        case .manual:
            return current == .manual ? (.noChange, .none) : (.applied, .pauseTriggers)
        }
    }
}

/// The single pending control request file, next to the wake request. Same IO
/// contract: atomic, best-effort, errors swallowed, one request at a time.
public enum AutomationControlRequestFile {
    public static func defaultURL(fileManager: FileManager = .default) -> URL {
        fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Keepresso", isDirectory: true)
            .appendingPathComponent("automation-requests", isDirectory: true)
            .appendingPathComponent("control.json")
    }

    public static func write(_ request: AutomationControlRequest, to url: URL = defaultURL()) {
        FileExclusiveLock.withLock(directory: url.deletingLastPathComponent(), name: ".control.lock") {
            guard let data = AutomationJSON.encodeData(request) else { return }
            try? FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: url, options: .atomic)
        }
    }

    public static func read(from url: URL = defaultURL()) -> AutomationControlRequest? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return AutomationJSON.decode(AutomationControlRequest.self, from: data)
    }

    /// Remove the file only if it still holds `requestId`, so a newer request
    /// written in between is left alone. True when this call removed it.
    @discardableResult
    public static func claim(requestId: String, at url: URL = defaultURL()) -> Bool {
        FileExclusiveLock.withLock(directory: url.deletingLastPathComponent(), name: ".control.lock") {
            guard let current = read(from: url), current.requestId == requestId else {
                return false
            }
            try? FileManager.default.removeItem(at: url)
            return true
        }
    }
}

/// Client-side control operations, shared by the CLI and the MCP server like
/// ``WakeClient``. Reading the mode is a plain status read. Changing it writes
/// the request file, rings the doorbell, and polls `status.json` for the
/// stamped outcome.
public struct ControlClient {
    public var now: () -> Date
    public var writeRequest: (AutomationControlRequest) -> Void
    public var claimRequest: (String) -> Bool
    public var readStatus: () -> StatusSnapshot?
    public var nudgeApp: () -> Bool
    public var sleep: (TimeInterval) -> Void
    public var isPidAlive: (Int32) -> Bool
    public var generateId: () -> String

    public init(
        now: @escaping () -> Date = Date.init,
        writeRequest: @escaping (AutomationControlRequest) -> Void = { AutomationControlRequestFile.write($0) },
        claimRequest: @escaping (String) -> Bool = { AutomationControlRequestFile.claim(requestId: $0) },
        readStatus: @escaping () -> StatusSnapshot? = { StatusFile.read() },
        nudgeApp: @escaping () -> Bool,
        sleep: @escaping (TimeInterval) -> Void = { Thread.sleep(forTimeInterval: $0) },
        isPidAlive: @escaping (Int32) -> Bool = { kill($0, 0) == 0 || errno == EPERM },
        generateId: @escaping () -> String = { UUID().uuidString.lowercased() }
    ) {
        self.now = now
        self.writeRequest = writeRequest
        self.claimRequest = claimRequest
        self.readStatus = readStatus
        self.nudgeApp = nudgeApp
        self.sleep = sleep
        self.isPidAlive = isPidAlive
        self.generateId = generateId
    }

    /// The current mode from the status file, without contacting the app.
    public func currentMode() -> LeaseOutcome {
        struct Payload: Codable {
            var mode: String
            var triggersEnabled: Bool
            var controlEnabled: Bool?
        }
        guard let snapshot = readStatus() else {
            return failure(2, "no status recorded yet. Launch the Keepresso app once.")
        }
        guard snapshot.pid > 1, isPidAlive(snapshot.pid) else {
            return failure(2, "Keepresso is not running.")
        }
        let mode = KeepressoMode.current(
            triggersEnabled: snapshot.triggersEnabled, triggersPaused: snapshot.triggersPaused)
        let json = AutomationJSON.encode(Payload(
            mode: mode.rawValue,
            triggersEnabled: snapshot.triggersEnabled,
            controlEnabled: snapshot.capabilities?.control
        ))
        let human = mode == .automatic ? "Automatic." : "Manual."
        return LeaseOutcome(exitCode: 0, json: json, human: human)
    }

    public func setMode(_ mode: KeepressoMode) -> LeaseOutcome {
        send(.setMode, mode: mode, minutes: nil)
    }

    public func start(minutes: Double?) -> LeaseOutcome {
        send(.start, mode: nil, minutes: minutes)
    }

    public func stop() -> LeaseOutcome {
        send(.stop, mode: nil, minutes: nil)
    }

    private func send(
        _ action: AutomationControlRequest.Action,
        mode: KeepressoMode?,
        minutes: Double?
    ) -> LeaseOutcome {
        if let minutes, !(minutes > 0 && minutes <= AutomationControl.maxMinutes) {
            return failure(64, "'\(minutes)' is not a positive number of minutes")
        }
        let request = AutomationControlRequest(
            requestId: generateId(),
            action: action,
            mode: mode,
            minutes: minutes,
            requestedAt: now()
        )
        writeRequest(request)
        guard nudgeApp() else {
            _ = claimRequest(request.requestId)
            return failure(2, "could not reach the Keepresso app. Is it installed?")
        }
        let deadline = request.requestedAt.addingTimeInterval(LeaseClient.ackTimeout)
        var polls = 0
        while true {
            if let snapshot = readStatus(), isPidAlive(snapshot.pid),
               snapshot.lastControlRequestId == request.requestId,
               let outcome = snapshot.lastControlRequestOutcome
                   .flatMap(AutomationControlOutcome.init(rawValue:)) {
                return render(outcome, request: request, snapshot: snapshot)
            }
            guard now() < deadline, polls < LeaseClient.maxAckPolls else { break }
            polls += 1
            sleep(LeaseClient.ackInterval)
        }
        _ = claimRequest(request.requestId)
        return failure(2, "the Keepresso app did not acknowledge the request. Update the app if it predates automation control.")
    }

    private func render(
        _ outcome: AutomationControlOutcome,
        request: AutomationControlRequest,
        snapshot: StatusSnapshot
    ) -> LeaseOutcome {
        struct Payload: Codable {
            var requestId: String
            var outcome: String
            var mode: String
            var isActive: Bool
        }
        let mode = KeepressoMode.current(
            triggersEnabled: snapshot.triggersEnabled, triggersPaused: snapshot.triggersPaused)
        let json = AutomationJSON.encode(Payload(
            requestId: request.requestId,
            outcome: outcome.rawValue,
            mode: mode.rawValue,
            isActive: snapshot.isActive
        ))
        switch outcome {
        case .applied, .noChange:
            let human: String
            switch request.action {
            case .setMode:
                human = mode == .automatic ? "Automatic." : "Manual."
            case .start:
                human = "Keeping the Mac awake."
            case .stop:
                human = "Not keeping awake."
            }
            return LeaseOutcome(exitCode: 0, json: json, human: human)
        case .disabled:
            return LeaseOutcome(
                exitCode: 4, json: json,
                human: "control by apps and scripts is turned off in Keepresso's preferences.")
        case .triggersOff:
            return LeaseOutcome(
                exitCode: 1, json: json,
                human: "Automatic needs trigger automation. Turn it on in Preferences > Triggers.")
        case .safetyPaused:
            return LeaseOutcome(
                exitCode: 1, json: json,
                human: "brewing is paused for battery or thermal safety.")
        case .invalid:
            return LeaseOutcome(exitCode: 64, json: json, human: "the app rejected the request as invalid.")
        }
    }

    private func failure(_ code: Int32, _ message: String) -> LeaseOutcome {
        struct Payload: Codable { var error: String }
        return LeaseOutcome(
            exitCode: code, json: AutomationJSON.encode(Payload(error: message)), human: message)
    }
}

public extension ControlClient {
    static func real() -> ControlClient {
        ControlClient(nudgeApp: AppDoorbell.ring)
    }
}
