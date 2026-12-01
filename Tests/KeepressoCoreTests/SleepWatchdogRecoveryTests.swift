import Foundation
import Testing
@testable import KeepressoCore

private final class SleepLoopProbe {
    let directory: URL
    let flag: URL
    let state: URL
    let writes: URL
    let failNext: URL
    let unreadable: URL
    let omitted: URL
    let shim: URL
    let app = Process()
    private let loop = Process()

    init(sharing other: SleepLoopProbe? = nil) throws {
        directory = other?.directory ?? FileManager.default.temporaryDirectory
            .appendingPathComponent("sleep-loop-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        flag = directory.appendingPathComponent("hold.flag")
        state = directory.appendingPathComponent("state")
        writes = directory.appendingPathComponent("writes")
        failNext = directory.appendingPathComponent("fail-next")
        unreadable = directory.appendingPathComponent("unreadable")
        omitted = directory.appendingPathComponent("omitted")
        shim = directory.appendingPathComponent("pmset")
        if other == nil {
            try Data("0\n".utf8).write(to: state)
            let quote = OsascriptAWDLWatchdog.shellSingleQuoted
            let script = """
            #!/bin/sh
            if [ "$1" = '-g' ]; then
                [ ! -f \(quote(unreadable.path)) ] || exit 1
                [ ! -f \(quote(omitted.path)) ] || exit 0
                printf 'SleepDisabled\\t'; cat \(quote(state.path)); exit 0
            fi
            [ "$1" = '-a' ] && [ "$2" = 'disablesleep' ] || exit 2
            echo "$3" >> \(quote(writes.path))
            if [ -f \(quote(failNext.path)) ]; then rm -f \(quote(failNext.path)); exit 1; fi
            printf '%s\\n' "$3" > \(quote(state.path)).tmp.$$
            mv -f \(quote(state.path)).tmp.$$ \(quote(state.path))
            """
            try script.write(to: shim, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: shim.path)
        }
        app.executableURL = URL(fileURLWithPath: "/bin/cat")
        app.standardInput = Pipe()
        app.standardOutput = FileHandle.nullDevice
        try app.run()
    }

    var level: String { ((try? String(contentsOf: state)) ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
    var attempts: [String] { ((try? String(contentsOf: writes)) ?? "").split(separator: "\n").map(String.init) }

    func start(viaAppleScript: Bool = false) throws {
        try #require(OsascriptSleepWatchdog(flagURL: flag, ownerPID: app.processIdentifier).createFlag())
        let production = OsascriptSleepWatchdog.watchdogCommand(flagPath: flag.path, appPID: app.processIdentifier)
        let command = production
            .replacingOccurrences(of: "/usr/bin/pmset", with: OsascriptAWDLWatchdog.shellSingleQuoted(shim.path))
            .replacingOccurrences(of: "sleep 2", with: "/bin/sleep 0.05")
            .replacingOccurrences(of: " </dev/null >/dev/null 2>&1 &", with: "")
        try #require(!command.contains("/usr/bin/pmset"))
        if viaAppleScript {
            loop.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            loop.arguments = ["-e", "do shell script \"\(OsascriptAWDLWatchdog.appleScriptEscaped(command))\""]
        } else {
            loop.executableURL = URL(fileURLWithPath: "/bin/sh")
            loop.arguments = ["-c", command]
        }
        loop.standardOutput = FileHandle.nullDevice
        loop.standardError = FileHandle.nullDevice
        try loop.run()
    }

    func waitForLevel(_ expected: String) async -> Bool {
        for _ in 0..<50 {
            if level == expected { return true }
            try? await Task.sleep(for: .milliseconds(40))
        }
        return false
    }

    func stopApp() {
        if app.isRunning { app.terminate(); app.waitUntilExit() }
        if loop.processIdentifier != 0 { loop.waitUntilExit() }
    }

    func cleanUp(removeDirectory: Bool = true) {
        stopApp()
        if removeDirectory { try? FileManager.default.removeItem(at: directory) }
    }
}

@Test func sleepWatchdogRepairsAnOffSettingWhileItsFlagStillExists() async throws {
    let probe = try SleepLoopProbe()
    defer { probe.cleanUp() }
    try probe.start()
    #expect(await probe.waitForLevel("1"))
    try Data("0\n".utf8).write(to: probe.state, options: .atomic)
    #expect(await probe.waitForLevel("1"))
    #expect(probe.attempts == ["1", "1"])
}

@Test func sleepWatchdogLeavesANewerOwnersFlagAndHoldInPlace() async throws {
    let old = try SleepLoopProbe()
    defer { old.cleanUp() }
    try old.start()
    #expect(await old.waitForLevel("1"))
    let new = try SleepLoopProbe(sharing: old)
    defer { new.cleanUp(removeDirectory: false) }
    try new.start()
    old.stopApp()
    #expect(try String(contentsOf: old.flag) == String(new.app.processIdentifier))
    #expect(await new.waitForLevel("1"))
}

@Test func sleepWatchdogReleasesOnExitWhenANewerRunNeverStartsItsLoop() async throws {
    let old = try SleepLoopProbe()
    defer { old.cleanUp() }
    try old.start()
    #expect(await old.waitForLevel("1"))
    let newer = try SleepLoopProbe(sharing: old)
    defer { newer.cleanUp(removeDirectory: false) }
    #expect(OsascriptSleepWatchdog(flagURL: old.flag, ownerPID: newer.app.processIdentifier).createFlag())
    old.stopApp()
    #expect(old.level == "0")
    #expect(try String(contentsOf: old.flag) == String(newer.app.processIdentifier))
}

@Test func sleepWatchdogRepairsWhenPMSetOmitsTheSetting() async throws {
    let probe = try SleepLoopProbe()
    defer { probe.cleanUp() }
    try probe.start()
    #expect(await probe.waitForLevel("1"))
    try Data().write(to: probe.omitted)
    try Data("0\n".utf8).write(to: probe.state, options: .atomic)
    #expect(await probe.waitForLevel("1"))
}

@Test func sleepWatchdogRetriesAFailedEnableInsteadOfLatchingSuccess() async throws {
    let probe = try SleepLoopProbe()
    defer { probe.cleanUp() }
    try Data().write(to: probe.failNext)
    try probe.start()
    #expect(await probe.waitForLevel("1"))
    #expect(probe.attempts == ["1", "1"])
}

@Test func sleepWatchdogAvoidsRepeatedWritesWhenTheSettingIsAlreadyOn() async throws {
    let probe = try SleepLoopProbe()
    defer { probe.cleanUp() }
    try probe.start()
    #expect(await probe.waitForLevel("1"))
    try await Task.sleep(for: .milliseconds(300))
    #expect(probe.attempts == ["1"])
    try FileManager.default.removeItem(at: probe.flag)
    #expect(await probe.waitForLevel("0"))
    #expect(probe.attempts == ["1", "0"])
}

@Test func sleepWatchdogRetainsItsHoldWhenAStateReadFails() async throws {
    let probe = try SleepLoopProbe()
    defer { probe.cleanUp() }
    try probe.start()
    #expect(await probe.waitForLevel("1"))
    try Data().write(to: probe.unreadable)
    try await Task.sleep(for: .milliseconds(300))
    #expect(probe.level == "1")
    #expect(probe.attempts == ["1"])
    try FileManager.default.removeItem(at: probe.flag)
    #expect(await probe.waitForLevel("0"))
}

@Test func sleepWatchdogRetriesAFailedReleaseAfterTheSessionEnds() async throws {
    let probe = try SleepLoopProbe()
    defer { probe.cleanUp() }
    try probe.start()
    #expect(await probe.waitForLevel("1"))
    try Data().write(to: probe.failNext)
    try FileManager.default.removeItem(at: probe.flag)
    #expect(await probe.waitForLevel("0"))
    #expect(probe.attempts == ["1", "0", "0"])
}

@Test func sleepWatchdogRetriesATransientRestoreFailureOnAppExit() async throws {
    let probe = try SleepLoopProbe()
    defer { probe.cleanUp() }
    try probe.start()
    try #require(await probe.waitForLevel("1"))
    try Data().write(to: probe.failNext)
    probe.stopApp()
    #expect(probe.level == "0")
    #expect(probe.attempts == ["1", "0", "0"])
}

@Test func sleepWatchdogReleasesItsOwnFlagOnAppExit() async throws {
    let probe = try SleepLoopProbe()
    defer { probe.cleanUp() }
    try probe.start(viaAppleScript: true)
    try #require(await probe.waitForLevel("1"))
    probe.stopApp()
    #expect(probe.level == "0")
    #expect(!FileManager.default.fileExists(atPath: probe.flag.path))
}
