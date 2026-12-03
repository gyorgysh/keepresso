import Testing
import Foundation
@testable import KeepressoCore

private final class GateFakeNetwork: NetworkMonitoring {
    var current: NetworkSnapshot
    init(_ s: NetworkSnapshot) { current = s }
}

private final class GateFakeWorkspace: WorkspaceMonitoring {
    var current: WorkspaceSnapshot
    init(_ s: WorkspaceSnapshot) { current = s }
}

private final class GateFakeDisplays: DisplayMonitoring {
    var current: DisplaySnapshot
    init(_ s: DisplaySnapshot) { current = s }
}

@MainActor
@Test func gateRuleStatesAreNilWhenDisabled() {
    let gate = TriggerGateController()
    gate.rebuild(rules: [.audioPlaying], combine: .any, enabled: false)
    #expect(gate.engine == nil)
    #expect(gate.ruleStates() == nil)
}

@MainActor
@Test func gateRuleStatesReflectTheLiveMonitorPastTheCache() {
    var now = Date(timeIntervalSinceReferenceDate: 0)
    let network = GateFakeNetwork(NetworkSnapshot(ssid: "Cafe"))
    let factory = TriggerFactory(network: network, now: { now })
    let gate = TriggerGateController(factory: factory, now: { now })

    gate.rebuild(rules: [.wifiSSID("Cafe")], combine: .any, enabled: true)
    #expect(gate.ruleStates()?.first?.satisfied == true)

    network.current = NetworkSnapshot(ssid: nil)
    #expect(gate.ruleStates()?.first?.satisfied == true)

    now = now.addingTimeInterval(1)
    #expect(gate.ruleStates()?.first?.satisfied == false)
}

@MainActor
@Test func gateReusesLiveTriggersSoGraceSurvivesAnUnrelatedEdit() {
    var now = Date(timeIntervalSinceReferenceDate: 0)
    let workspace = GateFakeWorkspace(WorkspaceSnapshot(
        runningBundleIDs: ["com.test"], frontmostBundleID: "com.test"
    ))
    let factory = TriggerFactory(
        displays: GateFakeDisplays(DisplaySnapshot(externalDisplayCount: 0, totalDisplayCount: 1)),
        workspace: workspace,
        now: { now }
    )
    let gate = TriggerGateController(factory: factory, now: { now })
    let appRule = TriggerRule.app(AppRule(bundleID: "com.test", match: .frontmost, grace: 60))

    gate.rebuild(rules: [appRule], combine: .any, enabled: true)
    gate.engine?.tick()
    #expect(gate.ruleStates()?.first?.satisfied == true)

    workspace.current = WorkspaceSnapshot(runningBundleIDs: [], frontmostBundleID: nil)
    now = now.addingTimeInterval(30)
    gate.rebuild(rules: [appRule, .externalDisplay], combine: .any, enabled: true)
    gate.engine?.tick()
    #expect(gate.ruleStates()?.first?.satisfied == true)

    now = now.addingTimeInterval(40)
    gate.engine?.tick()
    #expect(gate.ruleStates()?.first?.satisfied == false)
}

@MainActor
@Test func ruleStatesFlagTheGraceWindowAsInGrace() {
    var now = Date(timeIntervalSinceReferenceDate: 0)
    let workspace = GateFakeWorkspace(WorkspaceSnapshot(
        runningBundleIDs: ["com.test"], frontmostBundleID: "com.test"
    ))
    let factory = TriggerFactory(
        displays: GateFakeDisplays(DisplaySnapshot(externalDisplayCount: 0, totalDisplayCount: 1)),
        workspace: workspace,
        now: { now }
    )
    let gate = TriggerGateController(factory: factory, now: { now })
    gate.rebuild(
        rules: [.app(AppRule(bundleID: "com.test", match: .frontmost, grace: 60))],
        combine: .any, enabled: true
    )

    gate.engine?.tick()
    #expect(gate.ruleStates()?.first?.satisfied == true)
    #expect(gate.ruleStates()?.first?.inGrace == false)

    workspace.current = WorkspaceSnapshot(runningBundleIDs: [], frontmostBundleID: nil)
    now = now.addingTimeInterval(20)
    gate.engine?.tick()
    #expect(gate.ruleStates()?.first?.satisfied == true)
    #expect(gate.ruleStates()?.first?.inGrace == true)
    #expect(gate.ruleStates()?.first?.graceRemaining == 40)

    now = now.addingTimeInterval(50)
    gate.engine?.tick()
    #expect(gate.ruleStates()?.first?.satisfied == false)
    #expect(gate.ruleStates()?.first?.inGrace == false)
}

@MainActor
@Test func gateStopsWaitingForFreshReadingsAfterTheTimeout() async throws {
    let clock = TestClock(Date(timeIntervalSinceReferenceDate: 0))
    let processes = PSProcessLister(now: { clock.now }, fetch: { nil })
    let factory = TriggerFactory(processes: processes, now: { clock.now })
    let gate = TriggerGateController(factory: factory, now: { clock.now })
    gate.rebuild(rules: [.process("Xcode")], combine: .any, enabled: true)
    #expect(gate.triggerObservationsReady())

    gate.invalidateProcessObservations()
    #expect(!gate.triggerObservationsReady())
    clock.now += TriggerGateController.freshObservationTimeout - 1
    try await Task.sleep(for: .milliseconds(20))
    #expect(!gate.triggerObservationsReady())
    clock.now += 1
    #expect(gate.triggerObservationsReady())
}

@MainActor
@Test func timeAsleepDoesNotConsumeTheProcessRefreshTimeout() {
    let clock = TestClock(Date(timeIntervalSinceReferenceDate: 0))
    let lister = PSProcessLister(now: { clock.now }, fetch: { nil })
    let gate = TriggerGateController(factory: TriggerFactory(processes: lister), now: { clock.now })
    gate.rebuild(rules: [.process("Xcode")], combine: .any, enabled: true)
    gate.invalidateProcessObservations()
    clock.now += 3600
    #expect(!gate.triggerObservationsReady())
    clock.now += TriggerGateController.freshObservationTimeout
    #expect(gate.triggerObservationsReady())
}

private final class TestClock: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: Date
    init(_ start: Date) { stored = start }
    var now: Date {
        get { lock.lock(); defer { lock.unlock() }; return stored }
        set { lock.lock(); stored = newValue; lock.unlock() }
    }
}

@MainActor
@Test func sleepInvalidationLeavesAnAppRulesGraceAlone() {
    var now = Date(timeIntervalSinceReferenceDate: 0)
    let workspace = GateFakeWorkspace(WorkspaceSnapshot(
        runningBundleIDs: ["com.test"], frontmostBundleID: "com.test"
    ))
    let factory = TriggerFactory(
        displays: GateFakeDisplays(DisplaySnapshot(externalDisplayCount: 0, totalDisplayCount: 1)),
        workspace: workspace,
        now: { now }
    )
    let gate = TriggerGateController(factory: factory, now: { now })
    gate.rebuild(
        rules: [.app(AppRule(bundleID: "com.test", match: .frontmost, grace: 60))],
        combine: .any, enabled: true
    )
    gate.engine?.tick()
    workspace.current = WorkspaceSnapshot(runningBundleIDs: [], frontmostBundleID: nil)
    now = now.addingTimeInterval(20)
    gate.engine?.tick()
    #expect(gate.ruleStates()?.first?.inGrace == true)

    gate.invalidateProcessObservations()
    gate.engine?.tick()
    #expect(gate.ruleStates()?.first?.inGrace == true)
    #expect(gate.engine?.isSatisfied() == true)
}

@MainActor
@Test func heldRuleLabelsLeaveOutPermissionGatedRulesAndThrottle() {
    var now = Date(timeIntervalSinceReferenceDate: 0)
    let network = GateFakeNetwork(NetworkSnapshot(ssid: "Home"))
    let displays = GateFakeDisplays(DisplaySnapshot(externalDisplayCount: 1, totalDisplayCount: 2))
    let factory = TriggerFactory(displays: displays, network: network, now: { now })
    let gate = TriggerGateController(factory: factory, now: { now })
    #expect(gate.heldRuleLabels() == nil)

    gate.rebuild(rules: [.wifiSSID("Home"), .externalDisplay], combine: .any, enabled: true)
    // The Wi-Fi rule holds, but its name needs Location: never reported.
    #expect(gate.heldRuleLabels() == [TriggerRule.externalDisplay.label])

    displays.current = DisplaySnapshot(externalDisplayCount: 0, totalDisplayCount: 1)
    now = now.addingTimeInterval(1)
    #expect(gate.heldRuleLabels() == [TriggerRule.externalDisplay.label])
    now = now.addingTimeInterval(TriggerGateController.heldLabelsTTL)
    #expect(gate.heldRuleLabels() == [])
}

@MainActor
@Test func statusExcludesTrueConditionsInUnmatchedGroups() {
    let gate = TriggerGateController(factory: TriggerFactory(
        displays: GateFakeDisplays(DisplaySnapshot(externalDisplayCount: 1, totalDisplayCount: 2)),
        network: GateFakeNetwork(NetworkSnapshot(ssid: nil))
    ))
    gate.rebuild(ruleSet: RuleSet(groups: [
        RuleGroup(combine: .all, rules: [.externalDisplay, .wifiSSID("Office")]),
        RuleGroup(rules: [.externalDisplay])
    ]), enabled: true)
    #expect(gate.heldRuleLabels() == [TriggerRule.externalDisplay.label])
    #expect(gate.matchingGroupCount(in: gate.ruleStates() ?? []) == 1)
}
