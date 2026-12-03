import AppKit
import SwiftUI
import KeepressoCore

/// A short, illustrated walk through connecting Focus: add the shortcut once, then
/// add the Keepresso filter to each Focus. The pictures are simple wireframes of
/// the Shortcuts and System Settings screens, with the control to click outlined.
struct FocusSetupGuide: View {
    let connection: FocusConnection
    /// The Focus the rule names, shown as the one to pick in the wireframes.
    var focusName: String?
    @Binding var step: Int
    let close: () -> Void
    @State private var installFailed = false

    static let stepCount = 4

    var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Connect Focus").font(.headline)
                    Spacer()
                    StepDots(count: Self.stepCount, current: step)
                }
                picture
                    .frame(maxWidth: .infinity)
                    .frame(height: 150)
                caption
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    action
                    Spacer()
                    if step > 0 { Button("Back") { step -= 1 } }
                    if step < Self.stepCount - 1 {
                        Button("Continue") { step += 1 }
                    } else {
                        Button("Done", action: close)
                    }
                }
            }
            .font(.callout)
            .padding(4)
        }
        .onChange(of: connection.shortcutResponding) { _, responding in
            // The shortcut was just added: move on to the filter steps.
            if responding == true, step == 0 { step = 1 }
        }
    }

    private var target: String {
        if let focusName, !focusName.isEmpty { return focusName }
        return connection.names.first { !$0.isEmpty } ?? L("Focus")
    }

    @ViewBuilder private var picture: some View {
        switch step {
        case 0: ShortcutsImportWireframe()
        case 1: FocusListWireframe(names: listNames, target: target)
        case 2: FocusDetailWireframe(name: target)
        default: AppFiltersWireframe()
        }
    }

    private var listNames: [String] {
        var names = connection.names
        if !names.contains(where: { FocusRule.sameName($0, target) }) { names.insert(target, at: 0) }
        return Array(names.prefix(3))
    }

    @ViewBuilder private var caption: some View {
        switch step {
        case 0:
            VStack(alignment: .leading, spacing: 4) {
                Text("Keepresso reads your Focus with a small shortcut. Add it once and every Focus works, including ones you created.")
                Text("In Shortcuts, click Add Shortcut. Keepresso connects on its own.").foregroundStyle(.secondary)
            }
        case 1: Text("Open Focus settings and choose a Focus you want Keepresso to follow.")
        case 2: Text("Under Focus Filters, click Add Filter.")
        default: Text("Choose Keepresso. Repeat these steps for each Focus you use in rules.")
        }
    }

    @ViewBuilder private var action: some View {
        switch step {
        case 0:
            if connection.shortcutResponding == true {
                Done(text: "Shortcut connected")
            } else {
                Button("Add Shortcut…") { installFailed = !FocusConnection.openShortcutInstaller() }
                if installFailed {
                    Text("Could not open the shortcut in Shortcuts.").foregroundStyle(.red)
                } else {
                    ProgressView().controlSize(.small)
                }
            }
        case 1, 2:
            Button("Open Focus settings") { FocusConnection.openFocusSettings() }
        default:
            if connection.filterSeen { Done(text: "Keepresso receives Focus changes") }
        }
    }
}

private struct Done: View {
    let text: LocalizedStringKey
    var body: some View {
        Label(text, systemImage: "checkmark.circle.fill")
            .foregroundStyle(.green)
    }
}

private struct StepDots: View {
    let count: Int
    let current: Int
    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<count, id: \.self) { index in
                Circle()
                    .fill(index == current ? Color.accentColor : Color.secondary.opacity(0.3))
                    .frame(width: 6, height: 6)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Wireframe parts

/// A gray stand-in for text the user does not need to read.
private struct Bar: View {
    var width: CGFloat
    var height: CGFloat = 6
    var body: some View {
        Capsule().fill(Color.secondary.opacity(0.22)).frame(width: width, height: height)
    }
}

private struct AppIconStandIn: View {
    var size: CGFloat = 16
    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.25)
            .fill(Color.secondary.opacity(0.22))
            .frame(width: size, height: size)
    }
}

/// Outlines the control to click and points at it.
private struct ClickHere: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(3)
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(Color.accentColor, lineWidth: 2)
            )
            .overlay(alignment: .bottomTrailing) {
                Image(systemName: "cursorarrow")
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(.primary)
                    .shadow(color: Color(nsColor: .windowBackgroundColor), radius: 1)
                    .offset(x: 8, y: 10)
                    .accessibilityHidden(true)
            }
    }
}

private extension View {
    func clickHere() -> some View { modifier(ClickHere()) }
}

/// A miniature window with traffic lights.
private struct WireWindow<Content: View>: View {
    var width: CGFloat = 360
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                ForEach(0..<3, id: \.self) { _ in
                    Circle().fill(Color.secondary.opacity(0.3)).frame(width: 7, height: 7)
                }
            }
            .padding(8)
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(width: width, height: 146)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color(nsColor: .windowBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.secondary.opacity(0.3)))
        .font(.system(size: 11))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Screens

private struct ShortcutsImportWireframe: View {
    var body: some View {
        WireWindow(width: 260) {
            VStack(spacing: 8) {
                Image(systemName: "square.2.layers.3d.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(.secondary)
                Text(verbatim: "Keepresso Focus").font(.system(size: 12, weight: .semibold))
                Bar(width: 150)
                Spacer(minLength: 0)
                HStack(spacing: 10) {
                    Capsule().fill(Color.secondary.opacity(0.18)).frame(width: 70, height: 18)
                    Text("Add Shortcut")
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .frame(height: 18)
                        .background(Capsule().fill(Color.accentColor))
                        .clickHere()
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
        }
    }
}

/// System Settings, with Focus selected in the sidebar and the Focus list on the right.
private struct SettingsWindow<Detail: View>: View {
    var focusSelected = false
    @ViewBuilder let detail: Detail

    var body: some View {
        WireWindow {
            HStack(alignment: .top, spacing: 0) {
                VStack(alignment: .leading, spacing: 7) {
                    ForEach(0..<2, id: \.self) { _ in
                        HStack(spacing: 5) { AppIconStandIn(size: 12); Bar(width: 46) }
                    }
                    HStack(spacing: 5) {
                        Image(systemName: "moon.fill")
                            .font(.system(size: 8))
                            .foregroundStyle(.white)
                            .frame(width: 12, height: 12)
                            .background(RoundedRectangle(cornerRadius: 3).fill(Color.indigo))
                        Text("Focus")
                    }
                    .padding(.horizontal, 4)
                    .padding(.vertical, 2)
                    .background(RoundedRectangle(cornerRadius: 4)
                        .fill(focusSelected ? Color.accentColor.opacity(0.2) : .clear))
                    ForEach(0..<2, id: \.self) { _ in
                        HStack(spacing: 5) { AppIconStandIn(size: 12); Bar(width: 40) }
                    }
                }
                .padding(.horizontal, 8)
                .frame(width: 100, alignment: .leading)
                Divider()
                detail
                    .padding(.horizontal, 10)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
            }
        }
    }
}

private struct FocusRow: View {
    let name: String
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "moon.circle.fill").foregroundStyle(.secondary)
            Text(verbatim: name).lineLimit(1)
            Spacer(minLength: 4)
            Image(systemName: "chevron.right").font(.system(size: 8)).foregroundStyle(.tertiary)
        }
    }
}

private struct FocusListWireframe: View {
    let names: [String]
    let target: String

    var body: some View {
        SettingsWindow(focusSelected: true) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Focus").font(.system(size: 12, weight: .semibold))
                ForEach(names, id: \.self) { name in
                    if FocusRule.sameName(name, target) {
                        FocusRow(name: name).clickHere()
                    } else {
                        FocusRow(name: name).padding(3)
                    }
                }
            }
        }
    }
}

private struct FocusDetailWireframe: View {
    let name: String

    var body: some View {
        SettingsWindow(focusSelected: true) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 5) {
                    Image(systemName: "chevron.left").font(.system(size: 8)).foregroundStyle(.secondary)
                    Text(verbatim: name).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                }
                Bar(width: 180)
                Bar(width: 140)
                Text("Focus Filters").font(.system(size: 11, weight: .semibold)).padding(.top, 4)
                HStack {
                    Bar(width: 90)
                    Spacer(minLength: 4)
                    Text("Add Filter…")
                        .padding(.horizontal, 8)
                        .frame(height: 16)
                        .background(Capsule().fill(Color.secondary.opacity(0.18)))
                        .clickHere()
                }
            }
        }
    }
}

private struct AppFiltersWireframe: View {
    var body: some View {
        WireWindow(width: 280) {
            VStack(alignment: .leading, spacing: 8) {
                Bar(width: 90, height: 7)
                HStack(spacing: 6) { AppIconStandIn(size: 18); VStack(alignment: .leading, spacing: 3) { Bar(width: 60); Bar(width: 80, height: 4) } }
                    .padding(3)
                HStack(spacing: 6) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .frame(width: 18, height: 18)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(verbatim: "Keepresso").font(.system(size: 11, weight: .semibold))
                        Text("Connect a Focus").font(.system(size: 9)).foregroundStyle(.secondary)
                    }
                }
                .clickHere()
                HStack(spacing: 6) { AppIconStandIn(size: 18); VStack(alignment: .leading, spacing: 3) { Bar(width: 50); Bar(width: 70, height: 4) } }
                    .padding(3)
            }
            .padding(.horizontal, 14)
        }
    }
}
