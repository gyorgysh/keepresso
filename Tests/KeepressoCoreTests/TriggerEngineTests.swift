import Testing
import Foundation
@testable import KeepressoCore

private final class StubTrigger: Trigger {
    var satisfied: Bool
    let label: String
    private(set) var tickCount = 0
    init(_ satisfied: Bool, label: String = "stub") {
        self.satisfied = satisfied
        self.label = label
    }
    func tick() { tickCount += 1 }
    func isSatisfied() -> Bool { satisfied }
}

private final class FakeDisplays: DisplayMonitoring {
    var current: DisplaySnapshot
    init(_ s: DisplaySnapshot) { current = s }
}

private final class FakeNetwork: NetworkMonitoring {
    var current: NetworkSnapshot
    init(_ s: NetworkSnapshot) { current = s }
}


@Test func emptyEngineNeverFires() {
    #expect(TriggerEngine().isSatisfied() == false)
    #expect(TriggerEngine(combine: .all).isSatisfied() == false)
}

@Test func anyCombineIsOR() {
    let engine = TriggerEngine(combine: .any, triggers: [StubTrigger(false), StubTrigger(true)])
    #expect(engine.isSatisfied())
}

@Test func allCombineIsAND() {
    let on = StubTrigger(true)
    let off = StubTrigger(false)
    #expect(TriggerEngine(combine: .all, triggers: [on, off]).isSatisfied() == false)
    #expect(TriggerEngine(combine: .all, triggers: [on, StubTrigger(true)]).isSatisfied())
}


@Test func tickAdvancesEveryTriggerEvenWhenCombineShortCircuits() {
    let a = StubTrigger(true), b = StubTrigger(false)
    let engine = TriggerEngine(combine: .any, triggers: [a, b])
    engine.tick()
    _ = engine.isSatisfied()
    #expect(a.tickCount == 1)
    #expect(b.tickCount == 1)
}

@MainActor
@Test func gracePeriodSurvivesAnORShortCircuit() {
    var now = Date(timeIntervalSinceReferenceDate: 0)
    let game = StubTrigger(true, label: "gaming")
    let grace = GracePeriodTrigger(wrapping: game, grace: 300, now: { now })
    let audio = StubTrigger(true, label: "audio")
    let engine = TriggerEngine(combine: .any, triggers: [audio, grace])

    engine.tick()
    _ = engine.isSatisfied()
    #expect(grace.isSatisfied())

    game.satisfied = false
    now = now.addingTimeInterval(200)
    engine.tick()
    #expect(grace.isSatisfied())

    now = now.addingTimeInterval(150)
    engine.tick()
    #expect(!grace.isSatisfied())
}


@Test func externalDisplayTriggerReflectsMonitor() {
    let monitor = FakeDisplays(DisplaySnapshot(externalDisplayCount: 0, totalDisplayCount: 1))
    let trigger = ExternalDisplayTrigger(monitor: monitor)
    #expect(trigger.isSatisfied() == false)
    monitor.current = DisplaySnapshot(externalDisplayCount: 1, totalDisplayCount: 2)
    #expect(trigger.isSatisfied())
}

@Test func wifiTriggerMatchesExactSSID() {
    let monitor = FakeNetwork(NetworkSnapshot(ssid: "Cafe"))
    let trigger = WiFiSSIDTrigger(ssid: "Cafe", monitor: monitor)
    #expect(trigger.isSatisfied())

    monitor.current = NetworkSnapshot(ssid: "cafe")
    #expect(trigger.isSatisfied() == false)

    monitor.current = NetworkSnapshot(ssid: nil)
    #expect(trigger.isSatisfied() == false)
}

@Test func groupedEngineTruthTable() {
    for inner in CombineMode.allCases {
        for outer in CombineMode.allCases {
            for bits in 0..<8 {
                let a = bits & 1 != 0, b = bits & 2 != 0, c = bits & 4 != 0
                let triggers = [StubTrigger(a), StubTrigger(b), StubTrigger(c)]
                let engine = TriggerEngine(triggers: triggers)
                engine.configure(RuleSet(groups: [
                    RuleGroup(combine: inner, rules: [.externalDisplay, .gaming]),
                    RuleGroup(rules: [.audioPlaying])
                ], groupCombine: outer))
                engine.tick()
                let first = inner == .any ? a || b : a && b
                #expect(engine.isSatisfied() == (outer == .any ? first || c : first && c))
                #expect(triggers.allSatisfy { $0.tickCount == 1 })
            }
        }
    }
}

@Test func emptyGroupCannotSatisfyAll() {
    let engine = TriggerEngine(triggers: [StubTrigger(true)])
    engine.configure(RuleSet(groups: [RuleGroup(combine: .all), RuleGroup(rules: [.gaming])], groupCombine: .all))
    #expect(!engine.isSatisfied())
}
