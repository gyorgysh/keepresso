import SwiftUI
import KeepressoCore

struct SetupView: View {
    @Bindable var model: AppModel
    /// Closed Setup windows stay alive on current macOS; unmount the checklist
    /// while off screen so it stops observing AppModel. Starts false so a
    /// retained ordered-out scene does not mount until a visibility probe.
    @State private var windowVisible = false

    private var checks: [ReadinessCheck] { model.readiness.checks }

    var body: some View {
        Group {
            if windowVisible {
                VStack(alignment: .leading, spacing: 0) {
                    header

                    Divider()

                    Form {
                        Section {
                            ForEach(checks) { check in
                                CheckRow(check: check)
                            }
                        }
                    }
                    .settingsForm()
                }
                .onAppear { model.refreshReadiness() }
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
            if visible { model.refreshReadiness() }
        }
    }

    private var header: some View {
        SettingsWindowHeader(
            title: "Headless Setup",
            subtitle: "Checks an always-on Mac (e.g. a headless Mac mini) needs. Keepresso can read these but can't change the system ones, so use the links and commands below.",
            icon: "macmini",
            recheck: model.refreshReadiness
        )
    }
}
