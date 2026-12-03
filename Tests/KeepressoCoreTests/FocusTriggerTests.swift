import Foundation
import Testing
@testable import KeepressoCore

@Test func focusReaderRequiresAnExplicitCountAndName() {
    #expect(FocusReading(shortcutOutput: "Keepresso:0:\n") == .inactive)
    #expect(FocusReading(shortcutOutput: "Keepresso:1:Deep work") == .active("Deep work"))
    for invalid in [nil, "", "Work", "Keepresso:", "Keepresso:1:", "Keepresso:0:Work", "Keepresso:2:Work",
                    "Keepresso:1:A\nB", "Keepresso:1:A\rB", "Keepresso:1:A\r\nB"] {
        #expect(FocusReading(shortcutOutput: invalid) == .unavailable)
    }
}

@MainActor
@Test func focusChangesGateGroupedRulesAndProtectFocusNames() throws {
    let source = FocusObservations()
    source.allowsOffRules = true
    source.readingIsVerified = true
    let factory = TriggerFactory(focus: source)
    let on = TriggerRule.focus(FocusRule(name: "Work", isOn: true))
    let off = TriggerRule.focus(FocusRule(name: "Work", isOn: false))
    let set = RuleSet(groups: [RuleGroup(rules: [on]), RuleGroup(rules: [off])])
    #expect(try JSONDecoder().decode(RuleSet.self, from: JSONEncoder().encode(set)) == set)
    let gate = TriggerGateController(factory: factory)
    gate.rebuild(ruleSet: set, enabled: true)
    let leaves = try #require(gate.engine?.triggers)
    source.reading = .inactive
    #expect(leaves.map { $0.isSatisfied() } == [false, false])
    source.knownNames.insert("Work")
    #expect(!leaves[1].isSatisfied()) // A manually entered filter name alone cannot establish off.
    source.systemNames.insert("Work")
    for (reading, expected) in [(FocusReading.active("Work"), [true, false]),
                                (.active("Personal"), [false, true]),
                                (.inactive, [false, true]),
                                (.unavailable, [false, false])] {
        source.reading = reading
        #expect(leaves.map { $0.isSatisfied() } == expected)
    }
    source.reading = .active("Work")
    #expect(gate.heldRuleLabels() == [])
    // The filter alone proves "on" false but cannot prove "off" true.
    source.reading = .noConnectedFocus
    #expect(leaves.map { $0.isSatisfied() } == [false, false])
    #expect(source.matches(FocusRule(name: "Work", isOn: true)) == false)
    #expect(source.matches(FocusRule(name: "Work", isOn: false)) == nil)
}

@Test func focusNamesMatchRegardlessOfLetterCase() {
    let source = FocusObservations()
    source.allowsOffRules = true
    source.readingIsVerified = true
    source.knownNames = ["work"]
    source.systemNames = ["Work"]
    source.reading = .active("WORK")
    #expect(source.matches(FocusRule(name: "Work", isOn: true)) == true)
    #expect(source.matches(FocusRule(name: "work", isOn: false)) == false)
    source.reading = .active("Personal")
    #expect(source.matches(FocusRule(name: "work", isOn: false)) == true)
    #expect(source.matches(FocusRule(name: "Gym", isOn: true)) == nil)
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

@MainActor
@Test func focusConnectionReadsAtLaunchFallsBackOnlyWhenEnabledAndDiscardsStaleResponses() async throws {
    let suite = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    var now = 0.0
    var filter: String? = "Work"
    var reads = 0
    var shortcuts = 0
    var direct = FocusReading.inactive
    let connection = FocusConnection(defaults: defaults, now: { now }, readFilter: {
        reads += 1
        return filter
    }, readShortcut: {
        shortcuts += 1
        return direct
    })
    await connection.refresh()?.value
    #expect(connection.reading == .active("Work"))
    #expect(connection.names == ["Work"])
    filter = nil
    await connection.refresh()?.value
    #expect(reads == 1)
    now += 11
    await connection.refresh()?.value
    #expect(connection.reading == .noConnectedFocus)
    #expect(shortcuts == 0)
    connection.setReaderEnabled(true)
    await connection.refresh()?.value
    #expect(connection.reading == .inactive)
    #expect(shortcuts == 1)
    now += 11
    filter = "Personal"
    direct = .active("Personal")
    let stale = connection.refresh()
    connection.invalidate()
    await stale?.value
    #expect(connection.reading == .unavailable)
    #expect(connection.names == ["Work"])
    await connection.refresh()?.value
    #expect(connection.reading == .active("Personal"))
    #expect(shortcuts == 2)
    let restart = FocusConnection(defaults: defaults, readFilter: { nil }, readShortcut: { .unavailable })
    #expect(restart.names == ["Personal", "Work"])
    #expect(restart.reading == .unavailable)
    #expect(restart.readerEnabled)
    #expect(restart.observations.systemNames == ["Personal"])
}

@MainActor
private func makeConnection(_ defaults: UserDefaults, now: @escaping () -> TimeInterval,
                            filter: @escaping () async throws -> String?,
                            shortcut: @escaping () async -> FocusReading) -> FocusConnection {
    FocusConnection(defaults: defaults, now: now, readFilter: filter, readShortcut: shortcut)
}

private struct FilterUnreadable: Error {}

@MainActor
@Test func focusReaderBacksOffWhenItFailsAndRunsOnlyWhenNeeded() async throws {
    let suite = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    var now = 0.0
    var runs = 0
    var direct = FocusReading.unavailable
    let connection = makeConnection(defaults, now: { now }, filter: { nil }, shortcut: {
        runs += 1
        return direct
    })
    connection.setReaderEnabled(true)
    await connection.refresh(needsReader: false)?.value
    #expect(runs == 0)
    #expect(connection.reading == .noConnectedFocus)
    now += 11
    await connection.refresh()?.value
    #expect(runs == 1)
    #expect(connection.readerResponding == false)
    #expect(connection.reading == .noConnectedFocus)
    // A failed reader waits 60 seconds, then 120, and the editor does not override that.
    now += 11
    await connection.refresh(eagerReader: true)?.value
    #expect(runs == 1)
    now += 50
    await connection.refresh()?.value
    #expect(runs == 2)
    now += 61
    await connection.refresh()?.value
    #expect(runs == 2)
    direct = .inactive
    now += 60
    await connection.refresh()?.value
    #expect(runs == 3)
    #expect(connection.readerResponding == true)
    #expect(connection.reading == .inactive)
    // A working reader runs every 30 seconds, and its answer covers the reads between.
    now += 11
    await connection.refresh()?.value
    #expect(runs == 3)
    #expect(connection.reading == .inactive)
    now += 20
    await connection.refresh()?.value
    #expect(runs == 4)
    connection.setReaderEnabled(false)
    now += 11
    await connection.refresh()?.value
    #expect(runs == 4)
    #expect(connection.reading == .noConnectedFocus)
}

@MainActor
@Test func focusReaderDiscardsAResultFromBeforeAFilterChangeAndClearsFailedReadings() async throws {
    let suite = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    var now = 0.0
    var filter: String?
    var direct = FocusReading.active("Work")
    let connection = makeConnection(defaults, now: { now }, filter: { filter }, shortcut: { direct })
    let off = FocusRule(name: "Work", isOn: false)
    connection.setReaderEnabled(true)
    await connection.refresh()?.value
    #expect(connection.reading == .active("Work"))
    #expect(connection.observations.matches(off) == false)

    now += 11
    filter = "Personal"
    direct = .active("Personal")
    await connection.refresh()?.value
    #expect(connection.reading == .active("Personal"))
    #expect(connection.observations.matches(off) == true)

    now += 11
    filter = nil
    direct = .inactive
    await connection.refresh()?.value
    #expect(connection.reading == .inactive)
    #expect(connection.observations.matches(off) == true)

    now += 20
    direct = .unavailable
    await connection.refresh()?.value
    #expect(connection.reading == .inactive)
    now += 11
    await connection.refresh()?.value
    #expect(connection.reading == .noConnectedFocus)
    #expect(connection.observations.matches(off) == nil)

    now += 11
    filter = "Manually typed name"
    await connection.refresh()?.value
    #expect(connection.reading == .active("Manually typed name"))
    #expect(connection.observations.matches(off) == nil)
}

@MainActor
@Test func disablingFocusReaderStopsSavedOffRulesEvenWhenAKnownFilterIsActive() async throws {
    let suite = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    var filter: String?
    let connection = makeConnection(defaults, now: { 0 }, filter: { filter }, shortcut: { .active("Work") })
    connection.setReaderEnabled(true)
    await connection.refresh()?.value
    filter = "Personal"
    connection.setReaderEnabled(false)
    await connection.refresh()?.value
    #expect(connection.reading == .active("Personal"))
    #expect(connection.observations.matches(FocusRule(name: "Work", isOn: false)) == nil)
    #expect(connection.observations.matches(FocusRule(name: "Personal", isOn: true)) == true)
}

@MainActor
@Test func focusFilterErrorsStuckReadsAndStaleReadingsAreUnknown() async throws {
    let suite = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    var now = 0.0
    var mode = 0
    let connection = makeConnection(defaults, now: { now }, filter: {
        switch mode {
        case 1: throw FilterUnreadable()
        case 2: try await Task.sleep(for: .seconds(60)); return "Work"
        default: return "Work"
        }
    }, shortcut: { .unavailable })
    await connection.refresh()?.value
    #expect(connection.reading == .active("Work"))
    mode = 1
    now += 11
    await connection.refresh()?.value
    #expect(connection.reading == .unavailable)
    mode = 0
    now += 11
    await connection.refresh()?.value
    #expect(connection.reading == .active("Work"))
    // A read that never finishes is abandoned after 20 seconds.
    mode = 2
    now += 11
    connection.refresh()
    now += 21
    mode = 0
    let retry = connection.refresh()
    #expect(connection.reading == .unavailable)
    await retry?.value
    #expect(connection.reading == .active("Work"))
    // Nobody refreshed for over 30 seconds, so the old reading no longer counts.
    now += 31
    let late = connection.refresh()
    #expect(connection.reading == .unavailable)
    await late?.value
    // A filter delivery asks for a new read without dropping the current one.
    connection.requestRefresh()
    #expect(connection.reading == .active("Work"))
}

@MainActor
@Test func focusNamesMergeAcrossInstancesAndPreferTheSystemSpelling() async throws {
    let suite = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let app = makeConnection(defaults, now: { 0 }, filter: { nil }, shortcut: { .active("Work") })
    let intent = makeConnection(defaults, now: { 0 }, filter: { nil }, shortcut: { .unavailable })
    intent.remember("work")
    app.remember("Gym")
    #expect(app.names == ["Gym", "work"])
    app.remember("WORK")
    #expect(app.names == ["Gym", "work"])
    app.setReaderEnabled(true)
    await app.refresh()?.value
    #expect(app.names == ["Gym", "Work"])
    #expect(app.observations.isSystemName("work"))
}
