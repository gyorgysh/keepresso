import SwiftUI
import AppKit
import CoreWLAN
import KeepressoCore

struct WifiAssistantView: View {
    @Bindable var model: AppModel
    @State private var windowVisible = false
    @State private var copied = false
    @State private var actionNote: String?

    private var captive: CaptiveNetworkController { model.captive }

    var body: some View {
        Group {
            if windowVisible {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    Divider()
                    Form {
                        actions
                        if !captive.checks.isEmpty {
                            Section {
                                ForEach(captive.checks) { check in
                                    CheckRow(check: check)
                                }
                            } header: {
                                SettingsHeader("Diagnostics")
                            }
                        }
                    }
                    .settingsForm()
                }
                .onAppear { model.refreshCaptive() }
            } else {
                Color.clear
            }
        }
        .frame(width: 540, height: 580)
        .tint(.keepressoBrew)
        .glassWindowBackground()
        .centersAndFrontsWindow()
        .background(WindowVisibilityReader(isVisible: $windowVisible))
        .onChange(of: windowVisible) { _, visible in
            if visible { model.refreshCaptive() }
        }
    }

    private var header: some View {
        SettingsWindowHeader(
            title: "Public Wi-Fi",
            subtitle: "Open a network login page or troubleshoot your connection.",
            icon: "wifi",
            recheck: model.refreshCaptive
        )
    }

    private var actions: some View {
        Section {
            SettingRow("Captive portal", icon: "globe") {
                Button(captive.captiveDetected ? L("Open login page") : L("Open login page anyway")) {
                    openLoginPage()
                }
                .buttonStyle(.borderedProminent)
            }

            if let url = captive.portalURL {
                SettingNote {
                    Button("Open portal URL") { NSWorkspace.shared.open(url) }
                        .buttonStyle(.link)
                }
            }

            SettingRow("Wi-Fi radio", icon: "wifi") {
                Button("Turn Wi-Fi off and on") { cycleWiFi() }
            }
            SettingRow("DNS", icon: "server.rack") {
                Button("Flush DNS") { Task { await flushDNS() } }
            }

            Button(copied ? L("Copied!") : L("Copy diagnostics")) {
                copyDiagnostics()
            }
            .buttonStyle(.link)

            if let actionNote {
                SettingNote {
                    Text(actionNote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        } header: {
            SettingsHeader("Connection options")
        }
    }

    private func openLoginPage() {
        let cna = URL(fileURLWithPath: "/System/Library/CoreServices/Captive Network Assistant.app")
        if FileManager.default.fileExists(atPath: cna.path) {
            NSWorkspace.shared.open(cna)
            actionNote = L("Opened Captive Network Assistant.")
            return
        }
        if let url = URL(string: "http://captive.apple.com/hotspot-detect.html") {
            NSWorkspace.shared.open(url)
            actionNote = L("Opened captive.apple.com in your browser.")
        }
    }

    private func cycleWiFi() {
        guard let iface = CWWiFiClient.shared().interface() else {
            actionNote = L("Couldn't reach the Wi-Fi interface.")
            return
        }
        do {
            try iface.setPower(false)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                do {
                    try iface.setPower(true)
                    actionNote = L("Wi-Fi was turned off and back on.")
                    model.refreshCaptive()
                } catch {
                    actionNote = L("Wi-Fi was turned off but could not be turned back on. Use Control Center.")
                }
            }
        } catch {
            let device = captive.snapshot.wifiDevice ?? "en0"
            let command = "networksetup -setairportpower \(device) off; sleep 2; networksetup -setairportpower \(device) on"
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(command, forType: .string)
            actionNote = L("Couldn't toggle Wi-Fi from here. The command is on the clipboard.")
        }
    }

    private func flushDNS() async {
        if await model.flushDNS() {
            actionNote = L("DNS cache flushed.")
            model.refreshCaptive()
            return
        }
        let command = "sudo dscacheutil -flushcache; sudo killall -HUP mDNSResponder"
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(command, forType: .string)
        let helperReady = model.helperInstalled
            && (model.helper.daemonProtocolVersion ?? 0) >= HelperService.flushDNSMinProtocol
        if helperReady {
            actionNote = L("The flush didn't land. The command is on the clipboard.")
        } else {
            actionNote = L("The helper isn't installed or is still updating, so the flush command is on the clipboard.")
        }
    }

    private func copyDiagnostics() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(captive.snapshot.diagnosticsText, forType: .string)
        copied = true
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            copied = false
        }
    }
}
