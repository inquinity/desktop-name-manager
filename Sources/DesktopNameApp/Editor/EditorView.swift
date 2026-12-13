import DesktopNameCore
import SwiftUI

/// The label editor (spec 014 FR-004 to FR-009, contracts/app-ui.md §Editor, the approved mockups): the field, the
/// live preview, the style chips, color, position and size (always shown, prototype review round 9), and Remove
/// Label, Cancel and Apply. In its own window (spec 018) it also gets a session: the display menu, the "Replaces"
/// line and "Use as Defaults".
public struct EditorView: View {
    @Bindable var draft: EditorDraft
    let session: EditorSession?
    let onClose: () -> Void
    @FocusState private var fieldFocused: Bool
    @State private var customColor = Color(red: 1, green: 0.82, blue: 0.4)

    public init(draft: EditorDraft, session: EditorSession? = nil, onClose: @escaping () -> Void) {
        self.draft = draft
        self.session = session
        self.onClose = onClose
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            if let notice = draft.notice { Text(notice).font(.callout).foregroundStyle(.secondary) }
            field
            if let message = draft.message { messageLine(message) }
            PreviewView(image: draft.preview, description: previewDescription, loading: draft.state == .loading)
            if draft.state != .unsupported { options }
            buttons
            if let saved = session?.savedNotice {
                Text(saved).font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .trailing)
            } else if let failure = session?.defaultsFailure {
                Text(failure).font(.caption).foregroundStyle(.red)
            }
        }
        .padding(16)
        .frame(width: 420)
        .onAppear {
            fieldFocused = true
            // The color well starts on the draft's custom color (the label's own or the defaults), not a placeholder.
            if case let .custom(red, green, blue)? = draft.color { customColor = Color(red: red, green: green, blue: blue) }
        }
        .onExitCommand { close { draft.cancel() } }
        .onChange(of: draft.state) { _, state in if state == .closed { onClose() } }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Label this Desktop").font(.headline)
            if let session, session.displays.isMenu {
                Picker("Display", selection: Binding(get: { draft.display.uuid }, set: { uuid in
                    guard let entry = session.displays.entries.first(where: { $0.id == uuid }) else { return }
                    Task { await session.choose(entry.display) }
                })) {
                    ForEach(session.displays.entries) { entry in Text(entry.title).tag(entry.id) }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .fixedSize()
                .accessibilityLabel("Display")
            } else {
                Text(session?.displays.title(of: draft.display) ?? draft.display.name)
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            if let replaces = draft.replaces {
                Text(replaces).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var field: some View {
        TextField("Label this Desktop", text: Binding(get: { draft.text }, set: { draft.setText($0) }))
            .textFieldStyle(.roundedBorder)
            .focused($fieldFocused)
            .disabled(draft.state == .unsupported || draft.state == .applying || draft.state == .removing)
            .onSubmit { Task { await draft.apply() } }
            .accessibilityLabel("Label")
    }

    private func messageLine(_ message: String) -> some View {
        Label {
            Text(message)
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill")
        }
        .font(.callout)
        .foregroundStyle(.red)
        .accessibilityElement(children: .combine)
    }

    private var options: some View {
        VStack(alignment: .leading, spacing: 10) {
            StyleChips(selected: draft.style, chips: draft.chips, position: draft.position) { draft.setStyle($0) }
            if draft.style == .automatic, let look = draft.automaticLook {
                Text("Automatic picks \(look.rawValue.capitalized) for this spot")
                    .font(.caption).foregroundStyle(.secondary)
            }
            LabeledContent("Color") { colorControl }
            LabeledContent("Position") { PositionGrid(selected: draft.position) { draft.setPosition($0) } }
            LabeledContent("Size") {
                Picker("Size", selection: Binding(get: { draft.size }, set: { draft.setSize($0) })) {
                    Text("Small").tag(Size.small)
                    Text("Medium").tag(Size.medium)
                    Text("Large").tag(Size.large)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
        }
    }

    private enum ColorChoice: Hashable { case automatic, light, dark, custom }

    private var colorChoice: ColorChoice {
        switch draft.color {
        case nil: .automatic
        case .light?: .light
        case .dark?: .dark
        case .custom?: .custom
        }
    }

    private var colorControl: some View {
        HStack {
            Picker("Color", selection: Binding(get: { colorChoice }, set: { choose($0) })) {
                Text("Automatic").tag(ColorChoice.automatic)
                Text("Light").tag(ColorChoice.light)
                Text("Dark").tag(ColorChoice.dark)
                Text("Custom").tag(ColorChoice.custom)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            if colorChoice == .custom {
                ColorPicker("Custom color", selection: Binding(get: { customColor }, set: { customColor = $0; choose(.custom) }),
                            supportsOpacity: false)
                    .labelsHidden()
            }
        }
    }

    private func choose(_ choice: ColorChoice) {
        switch choice {
        case .automatic: draft.setColor(nil)
        case .light: draft.setColor(.light)
        case .dark: draft.setColor(.dark)
        case .custom:
            let rgb = NSColor(customColor).usingColorSpace(.sRGB) ?? .white
            draft.setColor(.custom(red: Double(rgb.redComponent), green: Double(rgb.greenComponent), blue: Double(rgb.blueComponent)))
        }
    }

    private var buttons: some View {
        HStack {
            if draft.currentLabel != nil {
                Button("Remove Label") { Task { await draft.remove() } }.disabled(!draft.canRemove)
            }
            Spacer()
            if let session {
                Button("Use as Defaults") { session.useAsDefaults() }
                    .disabled(!session.canUseAsDefaults)
                    .help("Use this style, color, position and size for new labels, here and in dnm")
            }
            Button("Cancel") { close { draft.cancel() } }
                .keyboardShortcut(.cancelAction)
            Button("Apply") { Task { await draft.apply() } }
                .keyboardShortcut(.defaultAction)
                .disabled(!draft.canApply)
        }
    }

    private func close(_ action: () -> Void) { action() }

    private var previewDescription: String {
        let text = draft.text.isEmpty ? "No label" : "\u{201C}\(draft.text)\u{201D}"
        let look = draft.style == .automatic ? (draft.automaticLook?.rawValue ?? "automatic") : StyleChips.name(draft.style).lowercased()
        return "\(text), \(look), \(draft.position.rawValue), \(draft.size.rawValue)"
    }
}

/// The nine positions as a three-by-three grid, laid out as they sit on the screen (contracts/app-ui.md §Editor, spec
/// 016). The rows come from `Position.allCases`, which is in grid order, so the grid cannot disagree with it.
struct PositionGrid: View {
    let selected: Position
    let select: (Position) -> Void
    static let rows: [[Position]] = stride(from: 0, to: Position.allCases.count, by: 3).map {
        Array(Position.allCases[$0..<min($0 + 3, Position.allCases.count)])
    }

    var body: some View {
        Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            ForEach(Self.rows, id: \.self) { row in
                GridRow {
                    ForEach(row, id: \.self) { position in
                        Button { select(position) } label: {
                            RoundedRectangle(cornerRadius: 3)
                                .fill(position == selected ? Color.accentColor : Color.secondary.opacity(0.25))
                                .frame(width: 26, height: 16)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(PositionName.of(position))
                        .accessibilityAddTraits(position == selected ? .isSelected : [])
                    }
                }
            }
        }
    }
}
