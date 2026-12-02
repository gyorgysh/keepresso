import AppIntents
import KeepressoCore

@MainActor
enum IntentContext {
    static weak var model: AppModel?
}

private enum IntentError: Error, CustomLocalizedStringResourceConvertible {
    case appNotReady
    case controlDisabled
    case triggersOff

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .appNotReady:
            "Keepresso is still starting up. Try again in a moment."
        case .controlDisabled:
            "Control by apps and scripts is turned off in Keepresso's preferences."
        case .triggersOff:
            "Automatic mode needs trigger automation. Turn it on in Keepresso's preferences."
        }
    }
}

/// Runs a command from Shortcuts through the same gate as `keepresso://` URLs.
@MainActor
private func performCommand(_ command: URLCommand) throws {
    guard try intentModel().handleExternal(command) else { throw IntentError.controlDisabled }
}

@MainActor
private func intentModel() throws -> AppModel {
    guard let model = IntentContext.model else { throw IntentError.appNotReady }
    return model
}

struct StartKeepingAwakeIntent: AppIntent {
    static let title: LocalizedStringResource = "Start Keeping Awake"
    static let description = IntentDescription(
        "Keeps the Mac awake, indefinitely or for a set number of minutes."
    )

    @Parameter(title: "Minutes", description: "Leave empty to keep awake indefinitely.")
    var minutes: Int?

    @MainActor
    func perform() async throws -> some IntentResult {
        let mode: SessionMode = if let minutes, minutes > 0 {
            .timed(duration: TimeInterval(minutes) * 60)
        } else {
            .indefinite
        }
        try performCommand(.start(mode: mode))
        return .result()
    }
}

struct StopKeepingAwakeIntent: AppIntent {
    static let title: LocalizedStringResource = "Stop Keeping Awake"
    static let description = IntentDescription(
        "Ends the keep-awake session so the Mac can sleep normally."
    )

    @MainActor
    func perform() async throws -> some IntentResult {
        try performCommand(.stop)
        return .result()
    }
}

struct ToggleKeepAwakeIntent: AppIntent {
    static let title: LocalizedStringResource = "Toggle Keep Awake"
    static let description = IntentDescription(
        "Starts a keep-awake session with your default duration, or stops the running one."
    )

    @MainActor
    func perform() async throws -> some IntentResult {
        try performCommand(.toggle)
        return .result()
    }
}

enum KeepressoModeOption: String, AppEnum {
    case automatic
    case manual

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Mode"
    static let caseDisplayRepresentations: [KeepressoModeOption: DisplayRepresentation] = [
        .automatic: "Automatic",
        .manual: "Manual",
    ]

    var mode: KeepressoMode {
        switch self {
        case .automatic: .automatic
        case .manual: .manual
        }
    }
}

struct SetKeepressoModeIntent: AppIntent {
    static let title: LocalizedStringResource = "Set Keepresso Mode"
    static let description = IntentDescription(
        "Switches between Automatic, which follows your trigger rules, and Manual."
    )

    @Parameter(title: "Mode")
    var mode: KeepressoModeOption

    @MainActor
    func perform() async throws -> some IntentResult {
        let model = try intentModel()
        guard model.automationControlEnabled else { throw IntentError.controlDisabled }
        if mode == .automatic, !model.triggersEnabled { throw IntentError.triggersOff }
        try performCommand(.setMode(mode.mode))
        return .result()
    }
}

struct KeepressoShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartKeepingAwakeIntent(),
            phrases: [
                "Start \(.applicationName)",
                "Keep my Mac awake with \(.applicationName)",
            ],
            shortTitle: "Start Keeping Awake",
            systemImageName: "cup.and.saucer.fill"
        )
        AppShortcut(
            intent: StopKeepingAwakeIntent(),
            phrases: [
                "Stop \(.applicationName)",
                "Let my Mac sleep with \(.applicationName)",
            ],
            shortTitle: "Stop Keeping Awake",
            systemImageName: "cup.and.saucer"
        )
    }
}
