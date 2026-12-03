import SwiftUI
import KeepressoCore

struct FocusRuleEditor: View {
    let connection: FocusConnection
    var original: FocusRule? = nil
    let add: (FocusRule) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var scope: Scope = .any
    @State private var name = ""
    @State private var isOn = true
    @State private var showGuide = false
    @State private var guideStep = 0

    private enum Scope: Hashable { case any, named }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var connected: Bool { connection.shortcutResponding == true }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Focus", systemImage: "moon.fill").font(.headline)
                Spacer()
                if !showGuide {
                    Button("Setup guide…") {
                        guideStep = connected ? 1 : 0
                        showGuide = true
                    }
                    .buttonStyle(.link)
                }
            }
            if showGuide {
                FocusSetupGuide(connection: connection,
                                focusName: scope == .named ? trimmedName : nil,
                                step: $guideStep) { showGuide = false }
            }

            Picker("Focus", selection: $scope) {
                Text("Any Focus").tag(Scope.any)
                Text("Specific Focus").tag(Scope.named)
            }
            .labelsHidden()
            .pickerStyle(.segmented)

            if scope == .any {
                Picker("When", selection: $isOn) {
                    Text("Any Focus is on").tag(true)
                    Text("No Focus is on").tag(false)
                }
            } else {
                namedFocus
            }

            if connected { currentReading }

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button {
                    if scope == .named { connection.remember(trimmedName) }
                    add(FocusRule(name: scope == .named ? trimmedName : nil, isOn: isOn))
                    dismiss()
                } label: {
                    Text(original == nil ? "Add" : "Save")
                }
                .disabled(scope == .named && trimmedName.isEmpty)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 440)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear {
            if let original {
                scope = original.name == nil ? .any : .named
                name = original.name ?? ""
                isOn = original.isOn
            }
            // A new rule usually means a Focus that still needs its filter, so walk
            // through setup. Editing shows it only while setup is incomplete.
            if original == nil || !connected || !connection.filterSeen {
                guideStep = connected ? 1 : 0
                showGuide = true
            }
        }
        .task {
            // Until the shortcut answers, check often so setup finishes on its own.
            while !Task.isCancelled {
                if connected {
                    connection.refresh()
                    try? await Task.sleep(for: .seconds(1))
                } else {
                    await connection.checkNow()
                    try? await Task.sleep(for: .seconds(3))
                }
            }
        }
    }

    private var namedFocus: some View {
        HStack {
            TextField("Focus name", text: $name)
                .textFieldStyle(.roundedBorder)
            if !connection.names.isEmpty {
                Menu("Focus") {
                    ForEach(connection.names, id: \.self) { knownName in
                        Button(knownName) { name = knownName }
                    }
                }
                .fixedSize()
            }
            Picker("When", selection: $isOn) {
                Text("is on").tag(true)
                Text("is off").tag(false)
            }
            .labelsHidden()
            .fixedSize()
        }
    }

    private var currentReading: some View {
        Group {
            switch connection.reading {
            case .unavailable: Text("Waiting for a Focus reading")
            case .inactive: Text("No Focus is active")
            case .active(let name): Text(L("Active Focus: %@", name))
            }
        }
        .font(.callout)
        .foregroundStyle(.secondary)
    }
}
