import WidgetKit
import KeepressoCore

/// The status fields beyond what the widgets show. Kept in one value so a
/// change to any of them, and only a change, triggers a `status.json` write.
struct StatusDetails: Equatable {
    var session: StatusSessionInfo?
    var mode: KeepressoMode
    var safety: StatusSafetyInfo?
    var capabilities: StatusCapabilities?
    var lastControlRequestId: String?
    var lastControlRequestOutcome: String?
}

/// Mirrors the session state into the App Group the widget extension reads and
/// reloads the widgets (and, on macOS 26, the Control Center control). Extracted
/// from ``AppModel`` so the "write then reload" block lives in one place instead
/// of being copied between the per-second sync and the stop-on-quit write.
/// Also mirrors the same state into `status.json` for the `keepresso` CLI,
/// which is signed separately and cannot join the Team-ID-scoped App Group.
@MainActor
final class WidgetStateSync {
    /// The App Group defaults shared with the widget extension, or `nil` when
    /// the group entitlement isn't available (unsigned dev builds).
    private let defaults = WidgetBridge.groupDefaults()
    private struct Written: Equatable {
        var state: SharedSessionState
        var leaseIDs: [String]
        var leasesEnabled: Bool
        var lastWakeRequestId: String?
        var lastWakeRequestOutcome: String?
        var details: StatusDetails?
    }
    private var last: Written?
    private let appVersion =
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String

    func write(
        _ state: SharedSessionState,
        leaseIDs: [String] = [],
        leasesEnabled: Bool = true,
        lastWakeRequestId: String? = nil,
        lastWakeRequestOutcome: String? = nil,
        details: StatusDetails? = nil
    ) {
        let written = Written(
            state: state, leaseIDs: leaseIDs, leasesEnabled: leasesEnabled,
            lastWakeRequestId: lastWakeRequestId, lastWakeRequestOutcome: lastWakeRequestOutcome,
            details: details
        )
        guard written != last else { return }
        let stateChanged = state != last?.state
        last = written
        StatusFile.write(StatusSnapshot(
            isActive: state.isActive,
            endsAt: state.endsAt,
            triggersEnabled: state.triggersEnabled,
            triggersPaused: state.triggersPaused,
            appVersion: appVersion,
            pid: ProcessInfo.processInfo.processIdentifier,
            writtenAt: Date(),
            leaseIDs: leaseIDs,
            leasesEnabled: leasesEnabled,
            lastWakeRequestId: lastWakeRequestId,
            lastWakeRequestOutcome: lastWakeRequestOutcome,
            schemaVersion: StatusSnapshot.currentSchemaVersion,
            session: details?.session,
            mode: details?.mode.rawValue,
            safety: details?.safety,
            capabilities: details?.capabilities,
            lastControlRequestId: details?.lastControlRequestId,
            lastControlRequestOutcome: details?.lastControlRequestOutcome
        ))
        // Widgets don't render leases or the status details: skip the reload
        // when only those parts of the snapshot moved.
        guard stateChanged, let defaults else { return }
        WidgetBridge.writeState(state, to: defaults)
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetBridge.statusWidgetKind)
        if #available(macOS 26.0, *) {
            ControlCenter.shared.reloadControls(ofKind: WidgetBridge.controlKind)
        }
    }

    /// Drop the change-detection cache so the next ``write`` lands on disk
    /// unconditionally. The cache compares against this process's memory,
    /// not the file, so a foreign write to `status.json` (an older app
    /// instance's dying "stopped" snapshot during a single-instance
    /// takeover) would otherwise stick until the state next changes. The
    /// automation doorbell forces a write for exactly that reason: an
    /// acquire acknowledgment must reflect this process, not the corpse.
    func forceNextWrite() {
        last = nil
    }

    func consumeCommand() -> WidgetCommand? {
        guard let defaults else { return nil }
        return WidgetBridge.consumeCommand(from: defaults)
    }
}
