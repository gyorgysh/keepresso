import SwiftUI
import AppKit
import KeepressoCore

struct HotspotPreferencesSection: View {
    @Bindable var model: AppModel
    @State private var location = LocationAuthorizer()
    @State private var password = ""
    @State private var saved = false
    @State private var saving = false
    @State private var credentialRevision = 0
    @State private var error: String?

    private func setting<Value>(_ key: WritableKeyPath<HotspotFallbackConfig, Value>) -> Binding<Value> {
        Binding(get: { model.hotspotConfig[keyPath: key] }, set: {
            var config = model.hotspotConfig; config[keyPath: key] = $0; model.hotspotConfig = config
        })
    }

    var body: some View {
        Section {
            SettingToggle("Automatic hotspot fallback", isOn: setting(\.enabled), icon: "personalhotspot")
            if model.hotspotConfig.enabled {
                SettingRow("Hotspot name", indented: true) {
                    HStack {
                        TextField("", text: setting(\.ssid))
                            .textFieldStyle(.roundedBorder)
                            .accessibilityLabel(Text("Hotspot name"))
                            .frame(minWidth: 100, maxWidth: 200)
                        Menu {
                            ForEach(model.hotspot.nearby, id: \.self) { ssid in
                                Button { var config = model.hotspotConfig; config.ssid = ssid; model.hotspotConfig = config } label: {
                                    Text(verbatim: ssid)
                                }
                            }
                            Divider()
                            Button("Refresh") { Task { await model.hotspot.scan() } }
                        } label: { Text("Choose network") }
                        .disabled(model.hotspot.scanning || !location.isAuthorized)
                    }
                }
                SettingRow("Hotspot password", indented: true) {
                    HStack {
                        SecureField("", text: $password)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityLabel(Text("Hotspot password"))
                            .frame(minWidth: 100, maxWidth: 200)
                        Button("Save password") {
                            let ssid = model.hotspotConfig.ssid
                            let value = password
                            saving = true; credentialRevision &+= 1
                            Task {
                                do {
                                    try await model.saveHotspotPassword(value, ssid: ssid)
                                    if model.hotspotConfig.ssid == ssid {
                                        credentialRevision &+= 1
                                        saved = true; password = ""; error = nil
                                    }
                                }
                                catch { if model.hotspotConfig.ssid == ssid { self.error = error.localizedDescription } }
                                saving = false
                            }
                        }
                        .disabled(saving || password.isEmpty || model.hotspotConfig.ssid.isEmpty || model.hotspotConfig.ssid.utf8.count > 32)
                    }
                }
                if saved {
                    SettingNote {
                        HStack {
                            Label("Password saved in Keychain", systemImage: "checkmark.circle")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("Forget password") {
                                let ssid = model.hotspotConfig.ssid
                                saving = true; credentialRevision &+= 1
                                Task {
                                    defer { saving = false }
                                    do {
                                        try await model.forgetHotspotPassword(ssid: ssid)
                                        if model.hotspotConfig.ssid == ssid {
                                            credentialRevision &+= 1
                                            saved = false
                                        }
                                    }
                                    catch { if model.hotspotConfig.ssid == ssid { self.error = error.localizedDescription } }
                                }
                            }
                            .disabled(saving)
                        }
                    }
                }
                SettingPicker("Allow fallback", selection: setting(\.scope), indented: true) {
                    Text("During keep-awake sessions").tag(HotspotFallbackConfig.Scope.activeSession)
                    Text("While the lid is closed").tag(HotspotFallbackConfig.Scope.closedDisplay)
                    Text("Whenever Keepresso is running").tag(HotspotFallbackConfig.Scope.always)
                }
                DisclosureGroup {
                    SettingPicker("Wait before connecting", selection: setting(\.delaySeconds), indented: true) {
                        ForEach(Array(Set([0.0, 5, 10, 30, 60, model.hotspotConfig.delaySeconds])).sorted(), id: \.self) { value in
                            Text(L("%d seconds", Int(value))).tag(value)
                        }
                    }
                    SettingPicker("Retry every", selection: setting(\.retrySeconds), indented: true) {
                        ForEach(Array(Set([15.0, 30, 60, 120, 300, model.hotspotConfig.retrySeconds])).sorted(), id: \.self) { value in
                            Text(L("%d seconds", Int(value))).tag(value)
                        }
                    }
                    SettingPicker("Minimum battery", selection: setting(\.minimumBatteryPercent), indented: true) {
                        Text("No minimum").tag(0)
                        ForEach(Array(Set([10, 20, 30, 50, model.hotspotConfig.minimumBatteryPercent])).filter { $0 > 0 }.sorted(), id: \.self) { value in Text(L("%d%%", value)).tag(value) }
                    }
                } label: {
                    SettingLabel("Connection options", indented: true)
                }
                SettingNote {
                    Label(status, systemImage: "personalhotspot")
                        .foregroundStyle(.secondary)
                }
                if !location.isAuthorized && !location.isPending {
                    SettingNote {
                        HStack {
                            Text("Allow Location access to find Wi-Fi networks.")
                            Spacer()
                            if location.canRequest { Button("Allow Location") { location.request() } }
                            Button("Open Settings") { openLocationSettings() }
                        }
                    }
                }
                if let error {
                    SettingNote {
                        Text(error).foregroundStyle(.orange)
                    }
                }
                if let scanError = model.hotspot.scanError {
                    SettingNote {
                        Text(scanError).foregroundStyle(.orange)
                    }
                }
                SettingNote {
                    HStack {
                        Button("Scan networks") { Task { await model.hotspot.scan() } }
                            .disabled(model.hotspot.scanning || !location.isAuthorized)
                        Button("Retry now") { model.hotspot.retryNow(); model.connectivityTick() }
                            .disabled(!saved || !location.isAuthorized)
                        Button("Wi-Fi Settings") {
                            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.wifi-settings-extension")!)
                        }
                    }
                }
            }
        } header: {
            SettingsHeader("Hotspot fallback")
        } footer: {
            Text("Enable Personal Hotspot on your phone. For iPhone discovery, choose Automatic under Ask to join hotspots in macOS Wi-Fi settings. Mobile data charges may apply.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .task(id: model.hotspotConfig.ssid) {
            password = ""; error = nil; saved = false
            credentialRevision &+= 1
            let revision = credentialRevision
            let ssid = model.hotspotConfig.ssid
            let present = await model.hasHotspotPassword(ssid: ssid)
            if !Task.isCancelled && revision == credentialRevision { saved = present }
        }
        .task(id: location.isAuthorized && model.hotspotConfig.enabled) {
            if location.isAuthorized && model.hotspotConfig.enabled { await model.hotspot.scan() }
        }
    }

    private var status: String {
        if model.hotspotConfig.enabled {
            if model.hotspotConfig.ssid.isEmpty { return L("Choose network") }
            if !saved { return L("Save the hotspot password first.") }
        }
        switch model.hotspot.status {
        case .off: return L("Hotspot fallback is off.")
        case .waiting: return L("Waiting for the selected keep-awake conditions.")
        case .monitoring: return L("Monitoring the connection.")
        case .wifiOff: return L("Turn on Wi-Fi to connect to the hotspot.")
        case .connecting: return L("Connecting to hotspot…")
        case .connected: return L("Connected to hotspot")
        case .needsPassword: return L("Save the hotspot password first.")
        case .failed(let message): return message
        }
    }

    private func openLocationSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices")!)
    }
}
