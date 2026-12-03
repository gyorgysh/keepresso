import SwiftUI

/// The building blocks every settings window shares (Preferences, Gaming &
/// Streaming), so rows, sub-controls, and popovers look and behave the same
/// wherever they live: an accent icon tile, a title, an optional short line,
/// and longer explanations tucked behind an info button.

/// A small tinted tile holding an SF Symbol, at the leading edge of a row.
struct SettingIcon: View {
    let systemName: String
    var tint: Color = .keepressoBrew
    var activePulse: Bool = false
    var size: CGFloat = SettingLabel.iconSize

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.5, weight: .semibold))
            .symbolRenderingMode(.monochrome)
            .symbolEffect(.variableColor.iterative, isActive: activePulse)
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(
                tint.opacity(0.13),
                in: RoundedRectangle(cornerRadius: size * 0.25, style: .continuous)
            )
            .accessibilityHidden(true)
    }
}

/// The label of a settings row: icon tile, title, optional info button, and an
/// optional short subtitle.
///
/// A dependent child row without its own icon passes `indented: true`, which
/// aligns its title with the parent row's title column.
struct SettingLabel: View {
    static let iconSize: CGFloat = 24
    static let spacing: CGFloat = 10

    private let title: Text
    private let icon: String?
    private let tint: Color
    private let activePulse: Bool
    private let subtitle: Text?
    private let info: String?
    private let indented: Bool

    init(
        _ title: LocalizedStringKey,
        icon: String? = nil,
        tint: Color = .keepressoBrew,
        activePulse: Bool = false,
        subtitle: LocalizedStringKey? = nil,
        info: String? = nil,
        indented: Bool = false
    ) {
        self.title = Text(title)
        self.icon = icon
        self.tint = tint
        self.activePulse = activePulse
        self.subtitle = subtitle.map { Text($0) }
        self.info = info
        self.indented = indented
    }

    /// For a localized key title paired with an already-localized dynamic subtitle.
    init(
        _ title: LocalizedStringKey,
        icon: String? = nil,
        tint: Color = .keepressoBrew,
        activePulse: Bool = false,
        subtitleText: String?,
        info: String? = nil,
        indented: Bool = false
    ) {
        self.title = Text(title)
        self.icon = icon
        self.tint = tint
        self.activePulse = activePulse
        self.subtitle = subtitleText.map { Text(verbatim: $0) }
        self.info = info
        self.indented = indented
    }

    /// For titles and subtitles that are already localized strings.
    init(
        verbatim title: String,
        icon: String? = nil,
        tint: Color = .keepressoBrew,
        activePulse: Bool = false,
        subtitle: String? = nil,
        info: String? = nil,
        indented: Bool = false
    ) {
        self.title = Text(verbatim: title)
        self.icon = icon
        self.tint = tint
        self.activePulse = activePulse
        self.subtitle = subtitle.map { Text(verbatim: $0) }
        self.info = info
        self.indented = indented
    }

    var body: some View {
        HStack(alignment: .center, spacing: Self.spacing) {
            if let icon {
                SettingIcon(systemName: icon, tint: tint, activePulse: activePulse)
            } else if indented {
                Color.clear.frame(width: Self.iconSize, height: 1)
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    title
                    if let info { InfoButton(text: info) }
                }
                if let subtitle {
                    subtitle
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.vertical, subtitle == nil ? 0 : 2)
    }
}

/// A switch row backed by `LabeledContent`, keeping any `InfoButton` in the
/// label column independent of the switch's tap target.
struct SettingToggle: View {
    private let accessibleTitle: Text
    private let label: SettingLabel
    @Binding private var isOn: Bool

    init(
        _ title: LocalizedStringKey,
        isOn: Binding<Bool>,
        icon: String? = nil,
        tint: Color = .keepressoBrew,
        subtitle: LocalizedStringKey? = nil,
        info: String? = nil,
        indented: Bool = false
    ) {
        self.accessibleTitle = Text(title)
        self.label = SettingLabel(
            title, icon: icon, tint: tint, subtitle: subtitle, info: info, indented: indented
        )
        self._isOn = isOn
    }

    init(
        _ title: LocalizedStringKey,
        isOn: Binding<Bool>,
        icon: String? = nil,
        tint: Color = .keepressoBrew,
        subtitleText: String?,
        info: String? = nil,
        indented: Bool = false
    ) {
        self.accessibleTitle = Text(title)
        self.label = SettingLabel(
            title, icon: icon, tint: tint, subtitleText: subtitleText, info: info, indented: indented
        )
        self._isOn = isOn
    }

    init(
        verbatim title: String,
        isOn: Binding<Bool>,
        icon: String? = nil,
        tint: Color = .keepressoBrew,
        subtitle: String? = nil,
        info: String? = nil,
        indented: Bool = false
    ) {
        self.accessibleTitle = Text(verbatim: title)
        self.label = SettingLabel(
            verbatim: title, icon: icon, tint: tint, subtitle: subtitle, info: info, indented: indented
        )
        self._isOn = isOn
    }

    var body: some View {
        LabeledContent {
            Toggle(isOn: $isOn) { accessibleTitle }
                .labelsHidden()
                .toggleStyle(.switch)
        } label: {
            label
        }
    }
}

/// A menu picker row backed by `LabeledContent` so macOS grouped forms preserve
/// the leading icon tile, subtitle, and info popover in the label column.
struct SettingPicker<SelectionValue: Hashable, Content: View>: View {
    private let accessibleTitle: Text
    private let label: SettingLabel
    @Binding private var selection: SelectionValue
    private let content: () -> Content

    init(
        _ title: LocalizedStringKey,
        selection: Binding<SelectionValue>,
        icon: String? = nil,
        tint: Color = .keepressoBrew,
        subtitle: LocalizedStringKey? = nil,
        info: String? = nil,
        indented: Bool = false,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.accessibleTitle = Text(title)
        self.label = SettingLabel(
            title, icon: icon, tint: tint, subtitle: subtitle, info: info, indented: indented
        )
        self._selection = selection
        self.content = content
    }

    init(
        verbatim title: String,
        selection: Binding<SelectionValue>,
        icon: String? = nil,
        tint: Color = .keepressoBrew,
        subtitle: String? = nil,
        info: String? = nil,
        indented: Bool = false,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.accessibleTitle = Text(verbatim: title)
        self.label = SettingLabel(
            verbatim: title, icon: icon, tint: tint, subtitle: subtitle, info: info, indented: indented
        )
        self._selection = selection
        self.content = content
    }

    var body: some View {
        LabeledContent {
            Picker(selection: $selection, content: content) { accessibleTitle }
                .labelsHidden()
                .pickerStyle(.menu)
        } label: {
            label
        }
    }
}

/// A row pairing a `SettingLabel` with any trailing control (button, slider,
/// shortcut recorder, or date picker).
struct SettingRow<Control: View>: View {
    private let label: SettingLabel
    private let control: () -> Control

    init(
        _ title: LocalizedStringKey,
        icon: String? = nil,
        tint: Color = .keepressoBrew,
        subtitle: LocalizedStringKey? = nil,
        info: String? = nil,
        indented: Bool = false,
        @ViewBuilder control: @escaping () -> Control
    ) {
        self.label = SettingLabel(
            title, icon: icon, tint: tint, subtitle: subtitle, info: info, indented: indented
        )
        self.control = control
    }

    init(
        _ title: LocalizedStringKey,
        icon: String? = nil,
        tint: Color = .keepressoBrew,
        subtitleText: String?,
        info: String? = nil,
        indented: Bool = false,
        @ViewBuilder control: @escaping () -> Control
    ) {
        self.label = SettingLabel(
            title, icon: icon, tint: tint, subtitleText: subtitleText, info: info, indented: indented
        )
        self.control = control
    }

    init(
        verbatim title: String,
        icon: String? = nil,
        tint: Color = .keepressoBrew,
        subtitle: String? = nil,
        info: String? = nil,
        indented: Bool = false,
        @ViewBuilder control: @escaping () -> Control
    ) {
        self.label = SettingLabel(
            verbatim: title, icon: icon, tint: tint, subtitle: subtitle, info: info, indented: indented
        )
        self.control = control
    }

    var body: some View {
        LabeledContent {
            control()
        } label: {
            label
        }
    }
}

/// A note under a row (a warning, a live status), lined up with the titles.
struct SettingNote<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: SettingLabel.spacing) {
            Color.clear.frame(width: SettingLabel.iconSize, height: 1)
            content
                .font(.caption)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// The header above a group of rows: a plain title with an optional info button.
struct SettingsHeader: View {
    private let title: Text
    private let info: String?

    init(_ title: LocalizedStringKey, info: String? = nil) {
        self.title = Text(title)
        self.info = info
    }

    init(verbatim title: String, info: String? = nil) {
        self.title = Text(verbatim: title)
        self.info = info
    }

    var body: some View {
        HStack(spacing: 4) {
            title
            if let info { InfoButton(text: info) }
        }
    }
}

extension View {
    /// The shared look of every settings page: a grouped form on the window glass.
    func settingsForm() -> some View {
        formStyle(.grouped)
            .scrollContentBackground(.hidden)
    }
}

struct SettingsWindowHeader: View {
    var title: LocalizedStringKey
    var subtitle: LocalizedStringKey
    var icon: String
    var info: String? = nil
    var recheck: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            SettingIcon(systemName: icon, size: 30)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(title).font(.title2.bold())
                    if let info { InfoButton(text: info) }
                }
                Text(subtitle)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Button(action: recheck) {
                Label("Re-check", systemImage: "arrow.clockwise")
            }
            .fixedSize()
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }
}

#Preview("Settings rows") {
    @Previewable @State var on = true
    @Previewable @State var off = false
    @Previewable @State var choice = 1
    Form {
        Section {
            SettingToggle(
                "Prevent system sleep",
                isOn: $on,
                icon: "powersleep",
                subtitle: "Starts a session as soon as Keepresso launches."
            )
            SettingToggle("Prevent display sleep", isOn: $off, icon: "display")
            SettingPicker("Method", selection: $choice, indented: true) {
                Text(verbatim: "1").tag(1)
                Text(verbatim: "2").tag(2)
            }
            SettingNote {
                Label("Needs Accessibility for this method.", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
            }
        } header: {
            SettingsHeader("Keep awake", info: "Info")
        }
    }
    .settingsForm()
    .tint(.keepressoBrew)
    .frame(width: 620, height: 360)
}
