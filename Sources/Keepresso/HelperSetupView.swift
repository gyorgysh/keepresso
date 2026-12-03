import SwiftUI
import ServiceManagement

struct HelperStatusRows: View {
    @Bindable var model: AppModel

    var body: some View {
        switch model.helper.status {
        case .enabled:
            SettingRow(
                "Administrator helper",
                icon: "checkmark.seal.fill",
                tint: .green,
                subtitle: "Helper installed. Closed-display mode, Keyboard Cleaner, fan boost, AWDL pausing, and DNS flush work without password prompts."
            ) {
                Button("Remove") { model.removeHelper() }
                    .disabled(model.helperOperationInFlight)
            }
            if let hint = model.helperRecoveryHint {
                SettingNote {
                    Label(hint, systemImage: "arrow.triangle.2.circlepath")
                        .foregroundStyle(.secondary)
                }
            }

        case .requiresApproval:
            SettingRow(
                "Administrator helper",
                icon: "hourglass",
                tint: .orange,
                subtitle: "One step left, in System Settings: under General ▸ Login Items & Extensions (\u{201C}Login Items\u{201D} on older macOS), find Keepresso in the \u{201C}Allow in the Background\u{201D} list and turn its switch ON. macOS asks for your administrator password once; this updates by itself when you're done."
            ) {
                Button("Open Login Items") { model.helper.openApprovalSettings() }
            }
        default:
            SettingRow(
                "Administrator helper",
                icon: "lock.shield",
                subtitle: "Install a small helper service so closed-display mode, Keyboard Cleaner, the thermal fan boost, AWDL pausing, and DNS flush work without password prompts. macOS will ask you to allow it in System Settings, once. Nothing else changes."
            ) {
                Button("Install Helper…") { model.installHelper() }
            }
        }
        if let error = model.helper.lastError {
            SettingNote {
                HelperFeatureNotice(model: model, message: error, helperOnly: true)
            }
        }
    }
}
