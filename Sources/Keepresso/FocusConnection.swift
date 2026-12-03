import AppIntents
import AppKit
import KeepressoCore

/// Added inside a Focus in System Settings. macOS runs it when that Focus turns on
/// or off, which tells Keepresso to read the Focus right away instead of polling.
struct KeepressoFocusFilter: SetFocusFilterIntent {
    static let title: LocalizedStringResource = "Connect a Focus"

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "Keepresso")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        if let focus = IntentContext.model?.focus {
            focus.filterDidChange()
        } else {
            // Delivered while the app is still launching: it reads the Focus at launch anyway.
            UserDefaults.standard.set(true, forKey: "focusFilterSeen")
        }
        return .result()
    }
}

extension FocusConnection {
    convenience init() {
        self.init(defaults: .standard, readShortcut: {
            await Task.detached(priority: .utility) { FocusReader.read() }.value
        })
    }

    /// Opens the bundled shortcut so Shortcuts offers to add it.
    static func openShortcutInstaller() -> Bool {
        guard let url = Bundle.main.url(forResource: FocusReader.shortcutName, withExtension: "shortcut") else {
            return false
        }
        return NSWorkspace.shared.open(url)
    }

    static func openFocusSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Focus-Settings.extension")!)
    }
}

private enum FocusReader {
    static let shortcutName = "Keepresso Focus"

    /// Called off the main actor while a Focus rule is in use or being edited.
    static func read() -> FocusReading {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let output = folder.appendingPathComponent("focus.txt")
        let process = Process()
        let finished = DispatchSemaphore(value: 0)
        process.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
        process.arguments = ["run", shortcutName, "--output-type", "public.plain-text"]
        process.standardInput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        process.terminationHandler = { _ in finished.signal() }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false,
                                                   attributes: [.posixPermissions: 0o700])
            defer { try? FileManager.default.removeItem(at: folder) }
            guard FileManager.default.createFile(atPath: output.path, contents: nil,
                                                 attributes: [.posixPermissions: 0o600]) else { return .unavailable }
            let stdout = try FileHandle(forWritingTo: output)
            defer { try? stdout.close() }
            // The CLI writes to its inherited stdout. Shortcuts itself needs
            // no output-file destination or permission for a temporary path.
            process.standardOutput = stdout
            try process.run()
            guard finished.wait(timeout: .now() + 15) == .success else {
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
