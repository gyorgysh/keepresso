import AppIntents
import AppKit
import KeepressoCore

struct KeepressoFocusFilter: SetFocusFilterIntent {
    static let title: LocalizedStringResource = "Connect a Focus"
    @Parameter(title: "Focus name") var name: String?

    var displayRepresentation: DisplayRepresentation {
        if let name, !name.isEmpty { return DisplayRepresentation(title: "\(name)") }
        return DisplayRepresentation(title: "Focus")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        // Only a hint to read again: the next refresh reads `current` back, so a
        // delayed delivery cannot restore an older Focus.
        let connection = IntentContext.model?.focus ?? FocusConnection()
        if let name { connection.remember(name) }
        connection.requestRefresh()
        return .result()
    }
}

extension FocusConnection {
    convenience init() {
        self.init(defaults: .standard, readFilter: {
            try await KeepressoFocusFilter.current.name
        }, readShortcut: {
            await Task.detached(priority: .utility) { FocusReader.read() }.value
        })
    }
}

private enum FocusReader {
    /// Called off the main actor, only after the user enables the local Shortcuts reader.
    static func read() -> FocusReading {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let output = folder.appendingPathComponent("focus.txt")
        let process = Process()
        let finished = DispatchSemaphore(value: 0)
        process.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
        process.arguments = ["run", "Keepresso Focus", "--output-type", "public.plain-text", "--output-path", output.path]
        process.standardInput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.terminationHandler = { _ in finished.signal() }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false,
                                                   attributes: [.posixPermissions: 0o700])
            defer { try? FileManager.default.removeItem(at: folder) }
            try process.run()
            guard finished.wait(timeout: .now() + 5) == .success else {
                if process.isRunning { process.terminate() }
                return .unavailable
            }
            guard process.terminationStatus == 0, let file = try? FileHandle(forReadingFrom: output) else {
                return .unavailable
            }
            defer { try? file.close() }
            guard let bytes = try file.read(upToCount: 1025), bytes.count < 1025 else { return .unavailable }
            return FocusReading(shortcutOutput: String(data: bytes, encoding: .utf8))
        } catch {
            return .unavailable
        }
    }
}
