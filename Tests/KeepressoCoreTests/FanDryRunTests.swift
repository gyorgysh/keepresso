import Testing
import Foundation
@testable import KeepressoCore


private final class FakeFanHelper: PrivilegedHelperCalling, @unchecked Sendable {
    private let lock = NSLock()
    private(set) var calls: [String] = []
    var accepts = true
    var refusalsBeforeAccepting = 0
    var releaseSucceeds = true
    var answersPing = true
    var dropped = false

    func ping() -> Bool { answersPing }
    func pingVersion() -> Int? { HelperService.protocolVersion }
    func setSleepDisabled(_ disabled: Bool) -> Bool { true }
    func setSleepHold(_ holding: Bool) -> Bool { true }
    func setAWDLHold(_ holding: Bool) -> Bool { true }
    func setPriorityHold(_ holding: Bool, pid: Int) -> Bool { true }

    func setFanHold(_ holding: Bool, percent: Int) -> Bool {
        lock.lock()
        calls.append(holding ? "hold(\(percent))" : "release")
        var ok = holding ? accepts : releaseSucceeds
        if holding, ok, refusalsBeforeAccepting > 0 {
            refusalsBeforeAccepting -= 1
            ok = false
        }
        lock.unlock()
        return ok
    }

    func fanHoldDropped() -> Bool? { lock.withLock { dropped } }
    func sleepNow() -> Bool { true }
    func applyWakeSchedule(oneShot: String?, repeatDays: String?, repeatTime: String?) -> Bool { true }
    func flushDNS() -> Bool { true }
    func setKeyboardLock(_ holding: Bool) -> Bool { true }

    var recorded: [String] {
        lock.lock()
        defer { lock.unlock() }
        return calls
    }
}

private final class FakeFans: FanInfoReading, @unchecked Sendable {
    var count: Int? = 2
    var idleRPM: Double = 1200
    var range: (min: Double, max: Double)? = (1000, 6000)
    var responsive = true
    var forcedPercent: Int?

    func fanCount() -> Int? { count }
    func currentRPM() -> Double? { rpm(ofFan: 0) }

    func rpm(ofFan index: Int) -> Double? {
        guard responsive, let percent = forcedPercent, let range else { return idleRPM }
        return range.min + Double(percent) / 100 * (range.max - range.min)
    }

    func rpmRange(ofFan index: Int) -> (min: Double, max: Double)? { range }
}

private final class RigHelper: PrivilegedHelperCalling, @unchecked Sendable {
    let inner = FakeFanHelper()
    let fans: FakeFans

    init(fans: FakeFans) {
        self.fans = fans
    }

    func ping() -> Bool { inner.ping() }
    func pingVersion() -> Int? { inner.pingVersion() }
    func setSleepDisabled(_ disabled: Bool) -> Bool { true }
    func setSleepHold(_ holding: Bool) -> Bool { true }
    func setAWDLHold(_ holding: Bool) -> Bool { true }
    func setPriorityHold(_ holding: Bool, pid: Int) -> Bool { inner.setPriorityHold(holding, pid: pid) }

    func setFanHold(_ holding: Bool, percent: Int) -> Bool {
        let ok = inner.setFanHold(holding, percent: percent)
        if ok { fans.forcedPercent = holding ? percent : nil }
        return ok
    }

    func fanHoldDropped() -> Bool? { inner.fanHoldDropped() }
    func sleepNow() -> Bool { true }
    func applyWakeSchedule(oneShot: String?, repeatDays: String?, repeatTime: String?) -> Bool { true }
    func flushDNS() -> Bool { true }
    func setKeyboardLock(_ holding: Bool) -> Bool { true }
}

@MainActor
private func makeController(
    fans: FakeFans,
    celsius: Double? = nil,
    sleeper: @escaping (TimeInterval) async -> Void = { _ in }
) -> (FanDryRunController, RigHelper) {
    let helper = RigHelper(fans: fans)
    let controller = FanDryRunController(
        helper: helper,
        fans: fans,
        readCelsius: { celsius },
        sleeper: sleeper
    )
    return (controller, helper)
}


@MainActor
@Test func dryRunStepsThroughTheLevelsAndReportsAllGood() async {
    let fans = FakeFans()
    let (controller, helper) = makeController(fans: fans, celsius: 61)
    controller.start()
    await controller.activeRun?.value

    guard case .finished(let report) = controller.phase else {
        Issue.record("expected a finished phase, got \(controller.phase)")
        return
    }
    #expect(report.verdict == .allGood)
    #expect(report.fanCount == 2)
    #expect(report.steps.map(\.percent) == FanDryRunController.levels)
    #expect(report.baselineRPM == [1200, 1200])
    #expect(report.hottestCelsius == 61)
    #expect(helper.inner.recorded == ["hold(50)", "hold(70)", "hold(90)", "release"])
    #expect(report.steps.last?.rpm.first == 1000 + 0.9 * 5000)
}

@MainActor
@Test func unresponsiveFansProduceAFailedVerdictAndStillRestore() async {
    let fans = FakeFans()
    fans.responsive = false
    let (controller, helper) = makeController(fans: fans)
    controller.start()
    await controller.activeRun?.value

    guard case .finished(let report) = controller.phase else {
        Issue.record("expected a finished phase, got \(controller.phase)")
        return
    }
    #expect(report.verdict == .fansDidNotRespond)
    #expect(helper.inner.recorded.last == "release")
}

@MainActor
@Test func unreachableHelperAbortsEarlyWithoutFurtherLevels() async {
    let fans = FakeFans()
    let (controller, helper) = makeController(fans: fans)
    helper.inner.accepts = false
    helper.inner.answersPing = false
    controller.start()
    await controller.activeRun?.value

    guard case .finished(let report) = controller.phase else {
        Issue.record("expected a finished phase, got \(controller.phase)")
        return
    }
    #expect(report.verdict == .helperUnavailable)
    #expect(report.steps.isEmpty)
    #expect(helper.inner.recorded == ["hold(50)", "release"])
}

@MainActor
@Test func aSlowFirmwareUnlockStillPassesOnceTheBoostLands() async {
    let fans = FakeFans()
    let (controller, helper) = makeController(fans: fans)
    helper.inner.refusalsBeforeAccepting = 1
    controller.start()
    await controller.activeRun?.value

    guard case .finished(let report) = controller.phase else {
        Issue.record("expected a finished phase, got \(controller.phase)")
        return
    }
    #expect(report.verdict == .allGood)
    #expect(report.steps.map(\.percent) == FanDryRunController.levels)
    #expect(helper.inner.recorded == ["hold(50)", "hold(70)", "hold(90)", "release"])
}

@MainActor
@Test func aHelperThatKeepsRefusingRunsEveryLevelThenReportsIt() async {
    let fans = FakeFans()
    let (controller, helper) = makeController(fans: fans)
    helper.inner.accepts = false
    controller.start()
    await controller.activeRun?.value

    guard case .finished(let report) = controller.phase else {
        Issue.record("expected a finished phase, got \(controller.phase)")
        return
    }
    #expect(report.verdict == .helperUnavailable)
    #expect(helper.inner.recorded == ["hold(50)", "hold(70)", "hold(90)", "release"])
}

@MainActor
@Test func alreadyFastFansDoNotProveThatARefusedBoostWorked() async {
    let fans = FakeFans()
    fans.idleRPM = 5900
    let (controller, helper) = makeController(fans: fans)
    helper.inner.accepts = false
    controller.start()
    await controller.activeRun?.value
    guard case .finished(let report) = controller.phase else {
        Issue.record("expected a finished fan test")
        return
    }
    #expect(report.verdict == .helperUnavailable)
}

@MainActor
@Test func fanlessMachineFinishesImmediately() async {
    let fans = FakeFans()
    fans.count = 0
    let (controller, helper) = makeController(fans: fans)
    controller.start()
    await controller.activeRun?.value

    guard case .finished(let report) = controller.phase else {
        Issue.record("expected a finished phase, got \(controller.phase)")
        return
    }
    #expect(report.verdict == .noFans)
    #expect(helper.inner.recorded.isEmpty)
}

@MainActor
@Test func cancelMidRunReleasesTheHoldAndEndsCancelled() async {
    let fans = FakeFans()
    let gate = AsyncGate()
    let (controller, helper) = makeController(fans: fans) { _ in
        await gate.pause()
    }
    controller.start()
    await Task.yield()
    await controller.cancelAndWait()

    #expect(controller.phase == .cancelled)
    #expect(helper.inner.recorded.last == "release")
    #expect(fans.forcedPercent == nil)
}

@MainActor
@Test func startWhileRunningIsIgnored() async {
    let fans = FakeFans()
    let (controller, helper) = makeController(fans: fans)
    controller.start()
    controller.start()
    await controller.activeRun?.value
    #expect(helper.inner.recorded == ["hold(50)", "hold(70)", "hold(90)", "release"])
}

@Test func respondedJudgesDeltaAndNearTopFallback() {
    #expect(FanDryRunReport.fanResponded(baseline: 1200, final: 1700, range: (1000, 6000)))
    #expect(!FanDryRunReport.fanResponded(baseline: 1200, final: 1250, range: (1000, 6000)))
    #expect(FanDryRunReport.fanResponded(baseline: 5600, final: 5700, range: (1000, 6000)))
    #expect(!FanDryRunReport.fanResponded(baseline: 1200, final: nil, range: (1000, 6000)))
    #expect(!FanDryRunReport.fanResponded(baseline: nil, final: 3000, range: nil))
}

private actor AsyncGate {
    func pause() async {
        try? await Task.sleep(for: .seconds(60))
    }
}

@MainActor
@Test func cooldownReleaseSupersedesBoostWaitingForFanTest() async {
    let helper = FakeFanHelper()
    var resumePreparation: CheckedContinuation<Void, Never>?
    let hold = ThermalFanHold(helper: helper, prepareBoost: {
        await withCheckedContinuation { resumePreparation = $0 }
    }, report: { _ in Issue.record("unexpected helper failure") })

    hold.set(80)
    while resumePreparation == nil { await Task.yield() }
    hold.set(nil)
    resumePreparation?.resume()
    await hold.write?.value
    #expect(helper.recorded == ["release"])
    #expect(!hold.occupiesFans)
}

@MainActor
@Test func thermalFanReleaseRetriesAfterHelperReturns() async {
    let helper = FakeFanHelper()
    let hold = ThermalFanHold(helper: helper, prepareBoost: {}, report: { _ in
        Issue.record("unexpected boost failure")
    })
    hold.set(80)
    await hold.write?.value
    helper.releaseSucceeds = false
    hold.set(nil)
    await hold.write?.value
    #expect(hold.occupiesFans)
    for _ in 0..<3 { hold.tick(helperInstalled: false) }
    #expect(helper.recorded == ["hold(80)", "release"])

    helper.releaseSucceeds = true
    for _ in 0..<3 { hold.tick(helperInstalled: true) }
    await hold.write?.value
    #expect(helper.recorded == ["hold(80)", "release", "release"])
    #expect(!hold.occupiesFans)
}

@MainActor
private func settle(_ hold: ThermalFanHold, ticks: Int) async {
    for _ in 0..<ticks {
        hold.tick(helperInstalled: true)
        await hold.write?.value
        for _ in 0..<20 { await Task.yield() }
    }
}

@MainActor
@Test func thermalBoostSurvivesASlowFirmwareUnlock() async {
    let helper = FakeFanHelper()
    helper.refusalsBeforeAccepting = 1
    var failures: [ThermalFanHold.Failure] = []
    let hold = ThermalFanHold(helper: helper, prepareBoost: {}, report: { failures.append($0) })
    hold.set(80)
    await hold.write?.value
    await settle(hold, ticks: 6)
    #expect(failures.isEmpty)
    #expect(hold.percent == 80)
    #expect(!helper.recorded.contains("release"))
}

@MainActor
@Test func thermalBoostTheFirmwareNeverAcceptsEndsAsDropped() async {
    let helper = FakeFanHelper()
    helper.accepts = false
    var failures: [ThermalFanHold.Failure] = []
    let hold = ThermalFanHold(helper: helper, prepareBoost: {}, report: { failures.append($0) })
    hold.set(80)
    await hold.write?.value
    helper.dropped = true
    await settle(hold, ticks: 3)
    #expect(failures == [.dropped])
    #expect(hold.percent == nil)
    #expect(helper.recorded.last == "release")
}

@MainActor
@Test func thermalBoostReportsRejectionWhenTheHelperIsGone() async {
    let helper = FakeFanHelper()
    helper.accepts = false
    helper.answersPing = false
    var failures: [ThermalFanHold.Failure] = []
    let hold = ThermalFanHold(helper: helper, prepareBoost: {}, report: { failures.append($0) })
    hold.set(80)
    await hold.write?.value
    #expect(failures == [.rejected])
    #expect(hold.percent == nil)
}
