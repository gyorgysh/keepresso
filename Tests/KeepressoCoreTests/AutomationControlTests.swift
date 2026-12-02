import Testing
import Foundation
@testable import KeepressoCore

private let base = Date(timeIntervalSince1970: 5_000_000)
private let reqId = "dddddddd-1111-2222-3333-444444444444"

private func context(
    control: Bool = true,
    triggersEnabled: Bool = true,
    triggersPaused: Bool = false,
    isActive: Bool = false,
    safetyPaused: Bool = false
) -> AutomationControl.Context {
    AutomationControl.Context(
        controlEnabled: control,
        triggersEnabled: triggersEnabled,
        triggersPaused: triggersPaused,
        isActive: isActive,
        safetyPaused: safetyPaused
    )
}

private func request(
    _ action: AutomationControlRequest.Action,
    mode: KeepressoMode? = nil,
    minutes: Double? = nil,
    id: String = reqId
) -> AutomationControlRequest {
    AutomationControlRequest(requestId: id, action: action, mode: mode, minutes: minutes, requestedAt: base)
}


@Test func currentModeFollowsTheMenuRule() {
    #expect(KeepressoMode.current(triggersEnabled: true, triggersPaused: false) == .automatic)
    #expect(KeepressoMode.current(triggersEnabled: true, triggersPaused: true) == .manual)
    #expect(KeepressoMode.current(triggersEnabled: false, triggersPaused: false) == .manual)
}

@Test func controlRequestsAreRefusedWhileTheUserOptedOut() {
    let off = context(control: false)
    #expect(AutomationControl.decide(request(.setMode, mode: .manual), context: off, now: base) == (.disabled, .none))
    #expect(AutomationControl.decide(request(.start), context: off, now: base) == (.disabled, .none))
    #expect(AutomationControl.decide(request(.stop), context: context(control: false, isActive: true), now: base) == (.disabled, .none))
}

@Test func modeSwitchMapsOntoTriggerPauseAndResume() {
    #expect(AutomationControl.decide(request(.setMode, mode: .manual), context: context(), now: base)
        == (.applied, .pauseTriggers))
    #expect(AutomationControl.decide(request(.setMode, mode: .automatic), context: context(triggersPaused: true), now: base)
        == (.applied, .resumeTriggers))
    #expect(AutomationControl.decide(request(.setMode, mode: .automatic), context: context(), now: base)
        == (.noChange, .none))
    #expect(AutomationControl.decide(request(.setMode, mode: .manual), context: context(triggersPaused: true), now: base)
        == (.noChange, .none))
}

@Test func automaticNeedsTriggersAndNeverTurnsThemOn() {
    let off = context(triggersEnabled: false)
    #expect(AutomationControl.decide(request(.setMode, mode: .automatic), context: off, now: base) == (.triggersOff, .none))
    #expect(AutomationControl.decide(request(.setMode, mode: .manual), context: off, now: base) == (.noChange, .none))
}

@Test func modeSwitchIsAllowedDuringASafetyPause() {
    // The session controller keeps enforcing the pause in either mode.
    let paused = context(triggersPaused: true, safetyPaused: true)
    #expect(AutomationControl.decide(request(.setMode, mode: .automatic), context: paused, now: base)
        == (.applied, .resumeTriggers))
}

@Test func startIsRefusedDuringASafetyPause() {
    #expect(AutomationControl.decide(request(.start), context: context(safetyPaused: true), now: base) == (.safetyPaused, .none))
}

@Test func startAndStopDecisions() {
    #expect(AutomationControl.decide(request(.start), context: context(), now: base) == (.applied, .start(.indefinite)))
    #expect(AutomationControl.decide(request(.start, minutes: 30), context: context(), now: base)
        == (.applied, .start(.timed(duration: 1_800))))
    #expect(AutomationControl.decide(request(.start, minutes: 0), context: context(), now: base) == (.invalid, .none))
    #expect(AutomationControl.decide(request(.stop), context: context(isActive: true), now: base) == (.applied, .stop))
    #expect(AutomationControl.decide(request(.stop), context: context(), now: base) == (.noChange, .none))
}

@Test func malformedControlRequestsAreInvalid() {
    #expect(AutomationControl.decide(request(.setMode), context: context(), now: base) == (.invalid, .none))
    #expect(AutomationControl.decide(request(.stop, id: "not-a-uuid"), context: context(isActive: true), now: base)
        == (.invalid, .none))
}

@Test func staleOrFutureRequestsAreIgnored() {
    let stale = AutomationControl.decide(
        request(.stop), context: context(isActive: true),
        now: base.addingTimeInterval(AutomationControl.maxRequestAge + 1))
    #expect(stale == (.invalid, .none))
    let future = AutomationControl.decide(
        request(.stop), context: context(isActive: true),
        now: base.addingTimeInterval(-(AutomationControl.maxRequestAge + 1)))
    #expect(future == (.invalid, .none))
}

@Test func controlRequestFileClaimsOnlyItsOwnRequest() throws {
    let dir = FileManager.default.temporaryDirectory
        .appendingPathComponent("control-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    let url = dir.appendingPathComponent("control.json")
    AutomationControlRequestFile.write(request(.setMode, mode: .automatic), to: url)
    #expect(AutomationControlRequestFile.read(from: url)?.mode == .automatic)
    #expect(!AutomationControlRequestFile.claim(requestId: "eeeeeeee-1111-2222-3333-444444444444", at: url))
    #expect(AutomationControlRequestFile.claim(requestId: reqId, at: url))
    #expect(AutomationControlRequestFile.read(from: url) == nil)
}


private func client(
    statuses: [StatusSnapshot?],
    written: @escaping (AutomationControlRequest) -> Void = { _ in },
    claimed: @escaping (String) -> Bool = { _ in true },
    nudge: Bool = true
) -> ControlClient {
    var queue = statuses
    return ControlClient(
        now: { base },
        writeRequest: written,
        claimRequest: claimed,
        readStatus: { queue.count > 1 ? queue.removeFirst() : queue.first ?? nil },
        nudgeApp: { nudge },
        sleep: { _ in },
        isPidAlive: { $0 == 77 },
        generateId: { reqId }
    )
}

private func acked(_ outcome: AutomationControlOutcome, paused: Bool = false) -> StatusSnapshot {
    StatusSnapshot(
        isActive: false, triggersEnabled: true, triggersPaused: paused, pid: 77, writtenAt: base,
        lastControlRequestId: reqId, lastControlRequestOutcome: outcome.rawValue
    )
}

@Test func controlClientWaitsForTheAppsAcknowledgment() throws {
    var sent: AutomationControlRequest?
    let pending = StatusSnapshot(isActive: false, triggersEnabled: true, triggersPaused: true, pid: 77, writtenAt: base)
    let outcome = client(statuses: [pending, pending, acked(.applied)], written: { sent = $0 })
        .setMode(.automatic)
    #expect(outcome.exitCode == 0)
    #expect(outcome.human == "Automatic.")
    #expect(outcome.json.contains("\"outcome\" : \"applied\""))
    #expect(sent?.action == .setMode)
    #expect(sent?.mode == .automatic)
}

@Test func controlClientMapsRefusalsToExitCodes() {
    #expect(client(statuses: [acked(.disabled)]).setMode(.manual).exitCode == 4)
    #expect(client(statuses: [acked(.triggersOff)]).setMode(.automatic).exitCode == 1)
    #expect(client(statuses: [acked(.safetyPaused)]).start(minutes: nil).exitCode == 1)
    #expect(client(statuses: [acked(.noChange, paused: true)]).setMode(.manual).exitCode == 0)
}

@Test func controlClientWithdrawsAnUnacknowledgedRequest() {
    var claimedId: String?
    let silent = StatusSnapshot(isActive: false, pid: 77, writtenAt: base)
    let outcome = client(statuses: [silent], claimed: { claimedId = $0; return true }).stop()
    #expect(outcome.exitCode == 2)
    #expect(claimedId == reqId)

    let unreachable = client(statuses: [silent], claimed: { claimedId = $0; return true }, nudge: false).stop()
    #expect(unreachable.exitCode == 2)
}

@Test func controlClientRejectsBadMinutesLocally() {
    var wrote = false
    let outcome = client(statuses: [nil], written: { _ in wrote = true }).start(minutes: -5)
    #expect(outcome.exitCode == 64)
    #expect(!wrote)
}

@Test func currentModeReadsStatusWithoutContactingTheApp() {
    let automatic = StatusSnapshot(
        isActive: true, triggersEnabled: true, triggersPaused: false, pid: 77, writtenAt: base,
        capabilities: StatusCapabilities(control: true, leases: true, wakeSchedule: false)
    )
    let outcome = client(statuses: [automatic], nudge: false).currentMode()
    #expect(outcome.exitCode == 0)
    #expect(outcome.json.contains("\"mode\" : \"automatic\""))
    #expect(outcome.json.contains("\"controlEnabled\" : true"))

    let dead = StatusSnapshot(isActive: false, pid: 5, writtenAt: base)
    #expect(client(statuses: [dead]).currentMode().exitCode == 2)
    #expect(client(statuses: [nil]).currentMode().exitCode == 2)
}


@Test func modeURLParses() {
    func parse(_ raw: String) -> URLCommand? { URL(string: raw).flatMap { URLCommand.parse($0) } }
    #expect(parse("keepresso://mode?set=automatic") == .setMode(.automatic))
    #expect(parse("keepresso://mode?set=Manual") == .setMode(.manual))
    #expect(parse("keepresso://mode") == nil)
    #expect(parse("keepresso://mode?set=auto") == nil)
}

@Test func onlyTheLeaseDoorbellBypassesTheControlGate() {
    #expect(!URLCommand.syncLeases.isControl)
    #expect(URLCommand.stop.isControl)
    #expect(URLCommand.toggle.isControl)
    #expect(URLCommand.start(mode: .indefinite).isControl)
    #expect(URLCommand.setMode(.manual).isControl)
}

@Test func modeCommandParses() throws {
    #expect(try CLIRequest.parse(["mode"]) == .mode(.show(json: false)))
    #expect(try CLIRequest.parse(["mode", "--json"]) == .mode(.show(json: true)))
    #expect(try CLIRequest.parse(["mode", "automatic"]) == .mode(.set(.automatic, json: false)))
    #expect(try CLIRequest.parse(["mode", "--json", "Manual"]) == .mode(.set(.manual, json: true)))
    #expect(throws: CLIUsageError.self) { try CLIRequest.parse(["mode", "auto"]) }
    #expect(throws: CLIUsageError.self) { try CLIRequest.parse(["mode", "manual", "automatic"]) }
}


private final class FakePower: PowerSourceMonitoring {
    var current = PowerSourceSnapshot(provider: .battery, isCharging: false, hasBattery: true, percentage: 64)
}

private final class FakeDisplays: DisplayMonitoring {
    var current = DisplaySnapshot(externalDisplayCount: 1, totalDisplayCount: 2)
}

@Test func systemReadingsComeFromInjectedSources() {
    let readings = SystemReadings.read(
        power: FakePower(), displays: FakeDisplays(),
        thermal: { .serious }, lowPowerMode: { true }, now: base
    )
    #expect(readings.battery == .init(source: "battery", hasBattery: true, charging: false, percent: 64))
    #expect(readings.thermalPressure == "serious")
    #expect(readings.lowPowerMode)
    #expect(readings.displays == .init(total: 2, external: 1))
}

@Test func statusJSONOnlyGrows() throws {
    // The original keys keep their names and places; new data sits beside them.
    let snapshot = StatusSnapshot(
        isActive: true, endsAt: nil, triggersEnabled: true, triggersPaused: false,
        appVersion: "1.0", pid: 77, writtenAt: base, leaseIDs: [], leasesEnabled: true,
        schemaVersion: StatusSnapshot.currentSchemaVersion,
        session: StatusSessionInfo(owner: "automatic", startedAt: base, holdingRules: ["Camera in use"]),
        mode: "automatic",
        safety: StatusSafetyInfo(pausedBy: nil, thermalGuardStage: "clear"),
        capabilities: StatusCapabilities(control: true, leases: true, wakeSchedule: false)
    )
    let report = StatusReport(
        appRunning: true, status: snapshot,
        system: SystemReadings.read(
            power: FakePower(), displays: FakeDisplays(),
            thermal: { .nominal }, lowPowerMode: { false }, now: base)
    )
    let data = try #require(AutomationJSON.encodeData(report))
    let object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    #expect(object["appRunning"] as? Bool == true)
    let status = try #require(object["status"] as? [String: Any])
    for key in ["isActive", "triggersEnabled", "triggersPaused", "pid", "writtenAt", "leaseIDs", "leasesEnabled"] {
        #expect(status[key] != nil, "missing original key \(key)")
    }
    #expect(status["mode"] as? String == "automatic")
    #expect((status["session"] as? [String: Any])?["owner"] as? String == "automatic")
    #expect((status["capabilities"] as? [String: Any])?["control"] as? Bool == true)
    #expect((object["system"] as? [String: Any])?["thermalPressure"] as? String == "nominal")
}

@Test func olderStatusFilesStillDecode() throws {
    let legacy = #"{"isActive":true,"triggersEnabled":false,"triggersPaused":false,"pid":12,"writtenAt":"2026-01-01T00:00:00Z"}"#
    let snapshot = try #require(AutomationJSON.decode(StatusSnapshot.self, from: Data(legacy.utf8)))
    #expect(snapshot.isActive)
    #expect(snapshot.session == nil)
    #expect(snapshot.mode == nil)
    #expect(snapshot.capabilities == nil)
}

@Test func unknownFutureValuesDoNotBreakDecoding() throws {
    let future = #"{"isActive":true,"triggersEnabled":true,"triggersPaused":false,"pid":12,"writtenAt":"2026-01-01T00:00:00Z","mode":"scheduled","session":{"owner":"calendar"},"extra":{"x":1}}"#
    let snapshot = try #require(AutomationJSON.decode(StatusSnapshot.self, from: Data(future.utf8)))
    #expect(snapshot.mode == "scheduled")
    #expect(snapshot.session?.owner == "calendar")
}
