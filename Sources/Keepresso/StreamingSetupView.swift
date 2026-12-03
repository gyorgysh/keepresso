import SwiftUI
import AppKit
import KeepressoCore

struct StreamingSetupView: View {
    @Bindable var model: AppModel

    @State private var statusPulse = 0
    /// Whether the window is actually on screen. The closed window keeps this
    /// shell alive on current macOS; the body unmounts while false. Starts
    /// false so a retained ordered-out scene does not subscribe timers until
    /// a visibility probe.
    @State private var windowVisible = false

    var body: some View {
        Group {
            if windowVisible {
                VStack(alignment: .leading, spacing: 0) {
                    header

                    Divider()

                    Form {
                        jitterSection
                        gameComfortSection
                        watchdogSection
                        helperSection
                        if !model.streaming.checks.isEmpty {
                            checksSection
                        }
                    }
                    .settingsForm()
                }
                .onAppear { model.refreshStreaming() }
                .onReceive(Timer.publish(every: 2, on: .main, in: .common).autoconnect()) { _ in
                    model.refreshAWDLState()
                }
                .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in
                    statusPulse &+= 1
                }
            } else {
                Color.clear
            }
        }
        .frame(width: 540, height: 580)
        .tint(.keepressoBrew)
        .glassWindowBackground()
        .centersAndFrontsWindow()
        // The closed window keeps this shell alive (see WindowVisibilityReader);
        // the body unmounts while hidden so ticks and Observation churn stop.
        .background(WindowVisibilityReader(isVisible: $windowVisible))
        .onChange(of: windowVisible) { _, visible in
            if visible { model.refreshStreaming() }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            SettingIcon(systemName: "gamecontroller.fill", size: 30)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text("Gaming & Streaming")
                        .font(.title2.bold())
                    InfoButton(text: L("macOS hops the Wi-Fi radio off-channel for AWDL about once a second, which shows up as ping spikes mid-game or mid-stream. Diagnose it here, and pause AWDL for the session if it's the culprit."))
                }
                Text("The stutter fix for streaming and online gaming.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Button {
                model.refreshStreaming()
            } label: {
                Label("Re-check", systemImage: "arrow.clockwise")
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    private var jitterSection: some View {
        Section {
            SettingRow(
                "Jitter test",
                icon: "waveform.path.ecg",
                subtitle: "Pings 1.1.1.1 five times a second for 10 seconds and checks whether latency spikes on AWDL's once-a-second cadence."
            ) {
                Button("Run Test") {
                    Task { await model.jitter.run() }
                }
                .disabled(model.jitter.state == .running)
            }

            switch model.jitter.state {
            case .idle:
                EmptyView()
            case .running:
                SettingNote {
                    HStack(spacing: 6) {
                        ProgressView().controlSize(.small)
                        Text("Measuring, about 10 seconds…")
                            .foregroundStyle(.secondary)
                    }
                }
            case .failed:
                SettingNote {
                    Text("The test couldn't run. Check that you're online and try again.")
                        .foregroundStyle(.orange)
                }
            case .finished(let report):
                SettingNote {
                    jitterResult(report)
                }
            }
        } header: {
            SettingsHeader("Jitter test")
        }
    }

    private func jitterResult(_ report: JitterReport) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: verdictGlyph(report.verdict))
                .foregroundStyle(verdictTint(report.verdict))
                .font(.title3)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(verdictHeadline(report.verdict))
                    .font(.callout.weight(.semibold))
                Text(report.summary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if report.verdict == .looksLikeAWDL {
                    Text("The watchdog below should smooth this out; re-run the test with it on to confirm.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.vertical, 2)
    }

    private func verdictHeadline(_ verdict: JitterVerdict) -> String {
        switch verdict {
        case .clean: L("Latency looks clean.")
        case .looksLikeAWDL: L("Once-a-second spikes: this looks like AWDL.")
        case .jittery: L("Spiky, but not on AWDL's cadence (congestion or a weak signal).")
        case .inconclusive: L("Not enough replies to judge.")
        }
    }

    private func verdictGlyph(_ verdict: JitterVerdict) -> String {
        switch verdict {
        case .clean: "checkmark.circle.fill"
        case .looksLikeAWDL: "exclamationmark.triangle.fill"
        case .jittery: "exclamationmark.circle.fill"
        case .inconclusive: "questionmark.circle.fill"
        }
    }

    private func verdictTint(_ verdict: JitterVerdict) -> Color {
        switch verdict {
        case .clean: .green
        case .looksLikeAWDL: .orange
        case .jittery: .orange
        case .inconclusive: .secondary
        }
    }

    private var gameComfortSection: some View {
        Section {
            if model.wakeHelperGate == .ready {
                SettingToggle(
                    "Give the game high CPU priority",
                    isOn: Binding(
                        get: { model.gamePriorityBoost },
                        set: { model.gamePriorityBoost = $0 }
                    ),
                    icon: "cpu",
                    info: L("Raises the active game or streaming app's CPU priority through the administrator helper, so background work (builds, backups, agent sessions) cannot steal frames. Normal priority comes back after you stop playing, and always when the game quits.")
                )
                if model.gamePriority.boostedPID != nil {
                    SettingNote {
                        Label(L("Boosting the current game."), systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    }
                }
            } else {
                SettingRow(
                    "Give the game high CPU priority",
                    icon: "lock.fill",
                    tint: .secondary,
                    info: L("Raises the active game or streaming app's CPU priority through the administrator helper, so background work (builds, backups, agent sessions) cannot steal frames. Normal priority comes back after you stop playing, and always when the game quits.")
                ) {
                    Image(systemName: "lock.fill")
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(L("Locked until the helper is ready"))
                }
                HelperLockedRow(model: model, context: .gamePriority)
            }

            SettingToggle(
                "Keep the display awake with a controller",
                isOn: Binding(
                    get: { model.controllerPokeWhileGaming },
                    set: { model.controllerPokeWhileGaming = $0 }
                ),
                icon: "gamecontroller",
                info: L("Controller input does not always count as user activity, so a gamepad-only session can dim or sleep the display mid-game. While a game is in front, a controller is connected, and a keep-awake session is active, Keepresso reports activity for you every half minute.")
            )
        } header: {
            SettingsHeader("While you play")
        }
    }

    private var watchdogSection: some View {
        Section {
            awdlStatusRow

            LabeledContent {
                Toggle(isOn: Binding(
                    get: { model.awdl.isRunning },
                    set: { model.setAWDLWatchdog($0) }
                )) {
                    Text("Pause AWDL now")
                }
                .labelsHidden()
                .toggleStyle(.switch)
                .disabled(model.awdl.isBusy)
            } label: {
                // The radiating waves animate only while the watchdog is
                // actively pausing AND the window is on screen: the closed
                // window keeps this view alive (see WindowVisibilityReader),
                // so an unconditional effect would render unseen frames forever.
                SettingLabel(
                    "Pause AWDL now",
                    icon: "dot.radiowaves.left.and.right",
                    activePulse: model.awdlStatus.isPausing && windowVisible,
                    info: L("Turns the pause on right now and keeps it on until you turn it off or quit Keepresso (it isn't tied to whether a keep-awake session is brewing). While it's on, AirDrop, Handoff, Sidecar, and Continuity Camera take a break, and the once-a-second lag spikes stop. Everything comes back the moment you turn it off or quit Keepresso; even if the app crashes, macOS is restored automatically. With the administrator helper installed the switch is always instant and silent; without it, macOS asks for your password once per launch (the system dialog may show “osascript”, which is Keepresso running the command).")
                )
            }

            if model.awdl.isBusy && !model.helperInstalled {
                SettingNote {
                    AdminAuthNote(purpose: L("pause AWDL (turn off the Wi-Fi AirDrop/Handoff radio hops)"))
                }
            }
            if let error = model.awdl.lastError {
                SettingNote {
                    HelperFeatureNotice(model: model, message: error)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            SettingToggle(
                "Pause AWDL automatically while gaming",
                isOn: Binding(
                    get: { model.awdlAutoWithGaming },
                    set: { model.awdlAutoWithGaming = $0 }
                ),
                icon: "bolt.badge.automatic",
                info: L("Watches for a game (or a cloud-gaming app like GeForce NOW) as the active window and pauses AWDL on its own, then lifts the pause a little after you switch away (the delay below). It only counts while the game is in front and in use, not just running in the background. Without the administrator helper, turning this on asks for your password once per app run, right now rather than mid-game; with the helper it never asks at all. No trigger setup needed: leave this on and forget it.")
            )

            SettingPicker(
                "Resume AWDL after leaving the game",
                selection: Binding(
                    get: { model.awdlGraceSeconds },
                    set: { model.awdlGraceSeconds = $0 }
                ),
                info: L("How long the pause lingers after the game stops being the active window, so a quick alt-tab doesn't flap the radios. Shorter brings AirDrop and Handoff back faster; longer rides out launchers and loading screens."),
                indented: true
            ) {
                Text("10 seconds").tag(TimeInterval(10))
                Text("30 seconds").tag(TimeInterval(30))
                Text("1 minute").tag(TimeInterval(60))
                Text("2 minutes").tag(TimeInterval(120))
                Text("5 minutes").tag(TimeInterval(300))
            }
            .disabled(!model.awdlAutoWithGaming)

            SettingToggle(
                "Notify when auto-pausing and resuming",
                isOn: Binding(
                    get: { model.awdlNotifications },
                    set: { model.awdlNotifications = $0 }
                ),
                info: L("Posts a notification when a game is detected and AWDL pauses, and again when it resumes. A notice that your administrator password is needed is always sent (even behind a fullscreen game), regardless of this switch."),
                indented: true
            )
        } header: {
            HStack {
                SettingsHeader("AWDL watchdog", info: L("macOS scans for AirDrop, Handoff, and Sidecar peers on the same Wi-Fi radio about once a second, and each hop can spike your ping. That reads as stutter in cloud gaming, remote play, and live streams. The watchdog turns those hops off (pausing the AWDL interface) while you play and brings everything back afterward, automatically with the game detection below or manually with the switch."))
                Spacer()
                Text(interfaceStateLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var helperSection: some View {
        Section {
            HelperStatusRows(model: model)
        } header: {
            SettingsHeader("Administrator helper")
        }
    }

    private var checksSection: some View {
        Section {
            ForEach(model.streaming.checks) { check in
                CheckRow(check: check)
            }
        }
    }

    @ViewBuilder
    private var awdlStatusRow: some View {
        let _ = statusPulse
        if let style = AWDLStatusStyle(model.awdlStatus) {
            HStack(spacing: SettingLabel.spacing) {
                SettingIcon(systemName: style.icon, tint: style.color)
                Text(style.text)
                    .font(.callout)
                Spacer(minLength: 0)
            }
        }
    }

    private var interfaceStateLabel: String {
        switch model.awdl.isInterfaceUp {
        case true: L("AWDL is on right now")
        case false: L("AWDL is off right now")
        case nil: L("AWDL state unknown")
        }
    }
}
