import Foundation
import Testing
@testable import KeepressoCore

@Test func focusShortcutOutputIsDecidedByTheNameAlone() {
    #expect(FocusReading(shortcutOutput: "Keepresso:0:\n") == .inactive)
    #expect(FocusReading(shortcutOutput: "Keepresso:1:Deep work") == .active("Deep work"))
    // Some macOS versions count a Focus as 0 items even while it is on.
    #expect(FocusReading(shortcutOutput: "Keepresso:0:Personal") == .active("Personal"))
    #expect(FocusReading(shortcutOutput: "Keepresso:1:Time: Off") == .active("Time: Off"))
    for invalid in [nil, "", "Work", "Keepresso:", "Keepresso:1", "Keepresso::Work", "Keepresso:x:Work",
                    "Other:1:Work", "Keepresso:1:A\nB", "Keepresso:1:A\rB", "Keepresso:1:A\r\nB"] {
        #expect(FocusReading(shortcutOutput: invalid) == .unavailable)
    }
}

@MainActor
@Test func focusRulesMatchAnyOrANamedFocusInGroups() throws {
    let source = FocusObservations()
    let factory = TriggerFactory(focus: source)
    let on = TriggerRule.focus(FocusRule(name: "Work", isOn: true))
    let off = TriggerRule.focus(FocusRule(name: "Work", isOn: false))
    let any = TriggerRule.focus(FocusRule(isOn: true))
    let none = TriggerRule.focus(FocusRule(isOn: false))
    let set = RuleSet(groups: [RuleGroup(rules: [on]), RuleGroup(rules: [off]),
                               RuleGroup(rules: [any]), RuleGroup(rules: [none])])
    #expect(try JSONDecoder().decode(RuleSet.self, from: JSONEncoder().encode(set)) == set)
    let gate = TriggerGateController(factory: factory)
    gate.rebuild(ruleSet: set, enabled: true)
    let leaves = try #require(gate.engine?.triggers)
    for (reading, expected) in [(FocusReading.unavailable, [false, false, false, false]),
                                (.active("Work"), [true, false, true, false]),
                                (.active("WORK"), [true, false, true, false]),
                                (.active("Personal"), [false, true, true, false]),
                                (.inactive, [false, true, false, true])] {
        source.reading = reading
        #expect(leaves.map { $0.isSatisfied() } == expected)
    }
    source.reading = .unavailable
    #expect(source.matches(FocusRule(name: "Work", isOn: false)) == nil)
    #expect(source.matches(FocusRule(isOn: false)) == nil)
}

@Test func groupedRuleSetsStayReadableByOlderVersions() throws {
    let set = RuleSet(groups: [RuleGroup(combine: .all, rules: [.audioPlaying, .externalDisplay]),
                               RuleGroup(rules: [.controllerConnected])], groupCombine: CombineMode.all)
    let data = try JSONEncoder().encode(set)
    #expect(try JSONDecoder().decode(RuleSet.self, from: data) == set)
    // RuleGroup decodes exactly the pre-grouping flat format.
    let legacy = try JSONDecoder().decode(RuleGroup.self, from: data)
    #expect(legacy.combine == .all)
    #expect(legacy.rules == [.audioPlaying, .externalDisplay, .controllerConnected])
    // A single group still writes only the flat format.
    let flat = try JSONSerialization.jsonObject(with: JSONEncoder().encode(RuleSet(combine: .all, rules: [.externalDisplay])))
    #expect(Set(try #require(flat as? [String: Any]).keys) == ["combine", "rules"])
}

@Test func olderVersionsCannotSilentlyIgnoreARequiredFocusCondition() throws {
    let focus = TriggerRule.focus(FocusRule(name: "Work", isOn: true))
    let flat = RuleSet(combine: .all, rules: [focus, .externalDisplay])
    let grouped = RuleSet(groups: flat.groups + [RuleGroup(rules: [.gaming])], groupCombine: .all)
    for ruleSet in [flat, grouped] {
        let data = try JSONEncoder().encode(ruleSet)
        #expect(try JSONDecoder().decode(RuleSet.self, from: data) == ruleSet)
        #expect(try JSONDecoder().decode(RuleGroup.self, from: data).rules.isEmpty)
    }
}

@Test func anUnreadableRequiredGroupCannotTurnAnANDIntoASingleRule() throws {
    let json = #"{"groups":[{"combine":"any","rules":[{"futureRule":{}}]},{"combine":"any","rules":[{"externalDisplay":{}}]}],"groupCombine":"all"}"#
    let set = try JSONDecoder().decode(RuleSet.self, from: Data(json.utf8))
    #expect(set.groups.count == 2)
    #expect(set.groups[0].rules.isEmpty)
    #expect(set.rules == [.externalDisplay])
    let data = try JSONEncoder().encode(set)
    #expect(try JSONDecoder().decode(RuleSet.self, from: data) == set)
    #expect(try JSONDecoder().decode(RuleGroup.self, from: data).rules.isEmpty)
}

@Test func anUnreadableConditionInvalidatesOnlyItsConjunction() throws {
    let json = #"{"groups":[{"combine":"all","rules":[{"futureRule":{}},{"externalDisplay":{}}]},{"rules":[{"gaming":{}}]}],"groupCombine":"any"}"#
    let set = try JSONDecoder().decode(RuleSet.self, from: Data(json.utf8))
    #expect(set.groups == [RuleGroup(rules: [.gaming])])
}

private final class ShortcutStub {
    var runs = 0
    var answer = FocusReading.inactive
}

@MainActor
private func makeConnection(_ defaults: UserDefaults, now: @escaping () -> TimeInterval,
                            stub: ShortcutStub) -> FocusConnection {
    FocusConnection(defaults: defaults, now: now, readShortcut: {
        stub.runs += 1
        return stub.answer
    })
}

@MainActor
@Test func focusConnectionRunsTheShortcutOnScheduleAndRemembersNames() async throws {
    let suite = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    var now = 0.0
    let stub = ShortcutStub()
    stub.answer = .active("Personal")
    let connection = makeConnection(defaults, now: { now }, stub: stub)
    #expect(connection.shortcutResponding == nil)
    await connection.refresh()?.value
    #expect(connection.reading == .active("Personal"))
    #expect(connection.shortcutResponding == true)
    #expect(connection.names == ["Personal"])
    now += 5
    await connection.refresh()?.value
    #expect(stub.runs == 1)
    now += 11
    stub.answer = .inactive
    await connection.refresh()?.value
    #expect(stub.runs == 2)
    #expect(connection.reading == .inactive)
    connection.remember("work")
    connection.remember("Work")
    let restart = makeConnection(defaults, now: { now }, stub: stub)
    #expect(restart.names == ["Personal", "Work"])
    #expect(restart.reading == .unavailable)
}

@MainActor
@Test func focusShortcutFailuresKeepTheLastReadingUntilItIsStale() async throws {
    let suite = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    var now = 0.0
    let stub = ShortcutStub()
    stub.answer = .active("Work")
    let connection = makeConnection(defaults, now: { now }, stub: stub)
    await connection.refresh()?.value
    stub.answer = .unavailable
    now += 15
    await connection.refresh()?.value
    #expect(connection.shortcutResponding == false)
    #expect(connection.reading == .active("Work"))
    now += 15
    await connection.refresh()?.value
    #expect(connection.reading == .active("Work"))
    now += 25
    await connection.refresh()?.value
    #expect(connection.reading == .unavailable)
    // It keeps trying, so adding the shortcut back recovers without a restart.
    stub.answer = .inactive
    now += 15
    await connection.refresh()?.value
    #expect(connection.shortcutResponding == true)
    #expect(connection.reading == .inactive)
}

@MainActor
@Test func checkNowRunsImmediatelyAndInvalidateDiscardsAStaleRun() async throws {
    let suite = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    var now = 0.0
    let stub = ShortcutStub()
    let connection = makeConnection(defaults, now: { now }, stub: stub)
    await connection.refresh()?.value
    stub.answer = .active("Gym")
    await connection.checkNow()
    #expect(stub.runs == 2)
    #expect(connection.reading == .active("Gym"))
    now += 15
    stub.answer = .active("Work")
    let stale = connection.refresh()
    connection.invalidate()
    await stale?.value
    #expect(connection.reading == .unavailable)
    await connection.refresh()?.value
    #expect(connection.reading == .active("Work"))
}

@MainActor
@Test func aStuckShortcutRunIsAbandoned() async throws {
    let suite = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    var now = 0.0
    var hang = true
    let connection = FocusConnection(defaults: defaults, now: { now }, readShortcut: {
        if hang { try? await Task.sleep(for: .seconds(60)) }
        return .active("Work")
    })
    connection.refresh()
    now += 21
    hang = false
    await connection.refresh()?.value
    #expect(connection.reading == .active("Work"))
}

@MainActor
@Test func aFilterDeliveryReadsAtOnceAndSlowsPollingForGood() async throws {
    let suite = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    var now = 0.0
    let stub = ShortcutStub()
    let connection = makeConnection(defaults, now: { now }, stub: stub)
    await connection.refresh()?.value
    #expect(connection.refreshInterval == FocusConnection.pollInterval)
    now += 2
    stub.answer = .active("Personal")
    connection.filterDidChange()
    await connection.refresh()?.value
    #expect(stub.runs == 2)
    #expect(connection.reading == .active("Personal"))
    // With a filter reporting changes, the timer only acts as a slow safety net.
    now += 60
    await connection.refresh()?.value
    #expect(stub.runs == 2)
    #expect(connection.reading == .active("Personal"))
    now += FocusConnection.filterPollInterval
    await connection.refresh()?.value
    #expect(stub.runs == 3)
    let restart = makeConnection(defaults, now: { now }, stub: stub)
    #expect(restart.filterSeen)
}
