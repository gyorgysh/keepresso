import Testing
import Foundation
@testable import KeepressoCore

private final class FetchStub: @unchecked Sendable {
    private let lock = NSLock()
    private var _output: String?
    private var _callCount = 0

    init(output: String?) { _output = output }

    var callCount: Int { lock.withLock { _callCount } }
    var output: String? {
        get { lock.withLock { _output } }
        set { lock.withLock { _output = newValue } }
    }

    func fetch() -> String? {
        lock.withLock {
            _callCount += 1
            return _output
        }
    }
}

private final class TestClock: @unchecked Sendable {
    private let lock = NSLock()
    private var _now = Date(timeIntervalSinceReferenceDate: 0)

    var now: Date {
        get { lock.withLock { _now } }
        set { lock.withLock { _now = newValue } }
    }

    func advance(_ seconds: TimeInterval) { now = now.addingTimeInterval(seconds) }
}

private func eventually(_ condition: @escaping () -> Bool) async -> Bool {
    for _ in 0 ..< 400 {
        if condition() { return true }
        try? await Task.sleep(nanoseconds: 5_000_000)
    }
    return condition()
}

@Test func firstReadIsEmptyThenRefreshLands() async {
    let stub = FetchStub(output: "node server.js\nffmpeg -i in.mov")
    let clock = TestClock()
    let lister = PSProcessLister(ttl: 3, now: { clock.now }, fetch: stub.fetch)

    #expect(lister.current.isEmpty)
    #expect(await eventually { lister.current == ["node server.js", "ffmpeg -i in.mov"] })
}

@MainActor
@Test func processRuleCannotReuseAProcessFromBeforeSleep() async throws {
    let stub = FetchStub(output: "/opt/homebrew/bin/example-build")
    let clock = TestClock()
    let lister = PSProcessLister(now: { clock.now }, fetch: stub.fetch)
    let gate = TriggerGateController(factory: TriggerFactory(processes: lister, now: { clock.now }))
    gate.rebuild(rules: [.process("example-build")], combine: .any, enabled: true)
    try #require(await eventually { lister.current == ["/opt/homebrew/bin/example-build"] })
    let engine = try #require(gate.engine)
    try #require(engine.isSatisfied())

    clock.advance(600)
    stub.output = "/usr/bin/other-process"
    gate.invalidateProcessObservations()
    #expect(!engine.isSatisfied())
    #expect(await eventually { gate.triggerObservationsReady() && lister.current == ["/usr/bin/other-process"] })
    #expect(!engine.isSatisfied())
}

@Test func processListerDiscardsReadAlreadyInFlightDuringInvalidation() async throws {
    let stub = FetchStub(output: "before-sleep")
    let started = DispatchSemaphore(value: 0)
    let finish = DispatchSemaphore(value: 0)
    let lister = PSProcessLister(fetch: {
        let output = stub.fetch()
        if output == "before-sleep" {
            started.signal()
            _ = finish.wait(timeout: .now() + .seconds(30))
        }
        return output
    })
    _ = lister.current
    defer { finish.signal() }
    let didStart = await waitOffPool(started)
    try #require(didStart)
    lister.invalidate()
    #expect(!lister.prepareFreshSnapshotIfNeeded())
    stub.output = "after-sleep"
    finish.signal()
    let ready = await eventually { lister.prepareFreshSnapshotIfNeeded() }
    try #require(ready)
    #expect(lister.current == ["after-sleep"])
    #expect(stub.callCount == 2)
}

@Test func freshCacheDoesNotRefetch() async {
    let stub = FetchStub(output: "node server.js")
    let clock = TestClock()
    let lister = PSProcessLister(ttl: 3, now: { clock.now }, fetch: stub.fetch)

    _ = lister.current
    #expect(await eventually { stub.callCount == 1 })

    clock.advance(2)
    for _ in 0 ..< 5 { #expect(lister.current == ["node server.js"]) }
    #expect(stub.callCount == 1)
}

@Test func staleReadReturnsSnapshotImmediatelyAndRefreshes() async {
    let stub = FetchStub(output: "old")
    let clock = TestClock()
    let lister = PSProcessLister(ttl: 3, now: { clock.now }, fetch: stub.fetch)

    _ = lister.current
    #expect(await eventually { stub.callCount == 1 })

    stub.output = "new"
    clock.advance(4)
    #expect(lister.current == ["old"])
    #expect(await eventually { lister.current == ["new"] })
    #expect(stub.callCount == 2)
}

@Test func onlyOneRefreshInFlightAtATime() async {
    let stub = FetchStub(output: "a")
    let clock = TestClock()
    let lister = PSProcessLister(ttl: 3, now: { clock.now }, fetch: stub.fetch)

    for _ in 0 ..< 5 { _ = lister.current }
    #expect(await eventually { stub.callCount >= 1 })
    _ = await eventually { false }
    #expect(stub.callCount == 1)
}

@Test func failedFetchResetsTheLatchAndKeepsTheSnapshot() async {
    let stub = FetchStub(output: "node server.js")
    let clock = TestClock()
    let lister = PSProcessLister(ttl: 3, now: { clock.now }, fetch: stub.fetch)

    _ = lister.current
    #expect(await eventually { lister.current == ["node server.js"] })

    stub.output = nil
    clock.advance(4)
    #expect(lister.current == ["node server.js"])
    #expect(await eventually { stub.callCount == 2 })
    #expect(lister.current == ["node server.js"])

    stub.output = "recovered"
    clock.advance(4)
    _ = lister.current
    #expect(await eventually { lister.current == ["recovered"] })
    #expect(stub.callCount == 3)
}

@Test func firstFetchFailureLeavesEmptyUntilALaterRefresh() async {
    let stub = FetchStub(output: nil)
    let clock = TestClock()
    let lister = PSProcessLister(ttl: 3, now: { clock.now }, fetch: stub.fetch)

    _ = lister.current
    #expect(await eventually { stub.callCount == 1 })
    #expect(lister.current.isEmpty)

    stub.output = "recovered"
    clock.advance(4)
    _ = lister.current
    #expect(await eventually { lister.current == ["recovered"] })
    #expect(stub.callCount == 2)
}

private func waitOffPool(_ semaphore: DispatchSemaphore) async -> Bool {
    await withCheckedContinuation { continuation in
        Thread {
            continuation.resume(returning: semaphore.wait(timeout: .now() + .seconds(30)) == .success)
        }.start()
    }
}
