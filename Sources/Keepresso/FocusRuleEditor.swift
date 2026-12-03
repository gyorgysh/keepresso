import SwiftUI
import KeepressoCore

struct FocusRuleEditor: View {
    let connection: FocusConnection
    var original: FocusRule? = nil
    let add: (FocusRule) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var selected: String?
    @State private var isOn = true
    @State private var installFailed = false
    @State private var showingSetup = false

    private var canSave: Bool {
        guard let selected else { return false }
        return isOn || (connection.readerEnabled && connection.observations.isSystemName(selected))
    }

    /// An edited rule keeps its own Focus listed even if the remembered names were reset.
    private var pickerNames: [String] {
        guard let original, !connection.names.contains(where: { FocusRule.sameName($0, original.name) })
        else { return connection.names }
        return connection.names + [original.name]
    }

    private var readerFailing: Bool { connection.readerEnabled && connection.readerResponding == false }

    @ViewBuilder
    private var setup: some View {
        Text("In System Settings, open a Focus, add the Keepresso filter, and type that Focus\u{2019}s name exactly. Then turn the Focus on once.")
        Button("Open Focus settings") {
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Focus-Settings.extension")!)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Focus", systemImage: "moon.fill").font(.headline)
            if pickerNames.isEmpty {
                setup
            } else {
                DisclosureGroup("Connect a Focus", isExpanded: $showingSetup) {
                    VStack(alignment: .leading, spacing: 8) { setup }
                }
            }
            if !pickerNames.isEmpty {
                HStack {
                    Picker("Focus", selection: $selected) {
                        ForEach(pickerNames, id: \.self) { Text(verbatim: $0).tag(Optional($0)) }
                    }
                    .labelsHidden()
                    Picker("Focus", selection: $isOn) {
                        Text("is on").tag(true)
                        Text("is off").tag(false)
                    }
                    .labelsHidden()
                }
            }
            switch connection.reading {
            case .unavailable: Text("Waiting for a Focus reading").foregroundStyle(.secondary)
            case .noConnectedFocus: Text("No connected Focus is on").foregroundStyle(.secondary)
            case .inactive: Text("No Focus is active").foregroundStyle(.secondary)
            case .active(let name): Text(L("Active Focus: %@", name)).foregroundStyle(.secondary)
            }
            if connection.names.isEmpty || !isOn || connection.readerEnabled {
                Divider()
                Text("The Focus reader checks the current Focus in Shortcuts when no Keepresso filter is active. Install it to detect when a Focus is off.")
                    .font(.callout)
                HStack {
                    if !connection.readerEnabled || readerFailing {
                        Button("Install Focus reader…") {
                            if let url = Bundle.main.url(forResource: "Keepresso Focus", withExtension: "shortcut"),
                               NSWorkspace.shared.open(url) {
                                connection.setReaderEnabled(true)
                                installFailed = false
                            } else {
                                installFailed = true
                            }
                        }
                    }
                    if connection.readerEnabled {
                        if readerFailing {
                            Button("Re-check") {
                                connection.setReaderEnabled(true)
                                connection.refresh(eagerReader: true)
                            }
                        }
                        Button("Disable reader") { connection.setReaderEnabled(false) }
                    }
                }
                if !isOn, connection.readerEnabled, !canSave {
                    Text("Turn on this Focus once with the reader enabled.").font(.callout)
                }
                if installFailed { Text("Could not open the Focus reader in Shortcuts.") }
                if readerFailing {
                    Text("Keepresso could not run the Focus reader. Check that a shortcut named Keepresso Focus is in Shortcuts.")
                        .font(.callout).foregroundStyle(.secondary)
                }
            }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button {
                    guard let selected else { return }
                    dismiss()
                    add(FocusRule(name: selected, isOn: isOn))
                } label: {
                    Text(original == nil ? "Add" : "Save")
                }
                .disabled(!canSave)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 420)
        .fixedSize(horizontal: false, vertical: true)
        .onChange(of: pickerNames, initial: true) { _, names in
            if selected == nil {
                selected = original.flatMap { original in
                    names.first { FocusRule.sameName($0, original.name) }
                } ?? names.first
            }
        }
        .onAppear { isOn = original?.isOn ?? true }
        .task {
            while !Task.isCancelled {
                connection.refresh(needsReader: true, eagerReader: true)
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }
}
