import AppKit
import DesktopNameCore
import SwiftUI

/// The main window, under the menu-bar item (spec 014, contracts/app-ui.md §Main window, FR-013, FR-013a, FR-016b).
public struct MainView: View {
    @Bindable var model: MainWindowModel
    @FocusState private var fieldFocused: Bool

    public init(model: MainWindowModel) {
        self.model = model
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            desktopRows
            labelField
            if let message = model.quick.message ?? model.message { MessageLine(text: message) }
            Divider()
            if let undo = model.state.undo { undoRow(undo) }
            actionRow
            Divider()
            labelsRow
            storageRow
            Divider()
            VStack(alignment: .leading, spacing: 2) {
                MenuRow(title: "Settings…", shortcut: "⌘,") { model.actions.openSettings(.general) }
                    .keyboardShortcut(",", modifiers: .command)
                MenuRow(title: "Configuration…") { model.actions.openSettings(.configuration) }
                MenuRow(title: "About \(AppInfo.displayName)") { model.actions.openSettings(.about) }
                MenuRow(title: "Quit", shortcut: "⌘Q") { model.actions.quit() }
                    .keyboardShortcut("q", modifiers: .command)
            }
        }
        .padding(14)
        .frame(width: 320)
        .onAppear { fieldFocused = true }
        .onExitCommand { model.actions.close() }
        .onChange(of: model.quick.state) { _, state in if state == .closed { model.actions.close() } }
    }

    /// The display, its Desktop's label and the label's format as a form: titles right-aligned in a column, values
    /// left-aligned beside them (spec 019 FR-001). The position is left out: the Desktop shows it.
    private var desktopRows: some View {
        let titles = ["Display", "Label", "Format"]
        let titleWidth = titles.map(InfoRow.measure).max() ?? 0
        return VStack(alignment: .leading, spacing: 4) {
            InfoRow(title: titles[0], value: model.display.name, titleWidth: titleWidth)
            InfoRow(title: titles[1], value: model.state.currentLabel?.text.value ?? "None",
                    titleWidth: titleWidth, dimmed: model.state.currentLabel == nil)
            InfoRow(title: titles[2], value: model.formatLine, titleWidth: titleWidth, wraps: true)
        }
    }

    /// While Undo is offered: what it undoes, and the button, edged in red because it lasts only 60 seconds
    /// (spec 019 FR-002).
    private func undoRow(_ undo: LabelingController.UndoOffer) -> some View {
        HStack(spacing: 8) {
            Text(undo.description)
            Spacer(minLength: 8)
            // The time left, quiet: small, gray, digits of one width; read on request, never announced.
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                let seconds = model.undoSecondsLeft()
                Text("\(seconds) s")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("\(seconds) seconds left")
            }
            Button("Undo") { Task { await model.undo() } }
                .disabled(model.working)
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.red.opacity(0.55), lineWidth: 1))
                .help("Available for 60 seconds after a change")
                .accessibilityLabel(undo.title)
                .accessibilityHint("Available for 60 seconds after a change")
        }
    }

    /// Remove Label on the left, Style and Preview on the right (spec 019 FR-002).
    private var actionRow: some View {
        HStack(spacing: 8) {
            if model.state.currentLabel != nil {
                Button("Remove Label") { Task { await model.remove() } }.disabled(model.working)
            }
            Spacer(minLength: 0)
            Button("Style and Preview…") { model.actions.openEditor() }
        }
    }

    private var labelField: some View {
        HStack(spacing: 8) {
            TextField("Label this Desktop", text: Binding(get: { model.quick.text }, set: { model.quick.setText($0) }))
                .textFieldStyle(.roundedBorder)
                .focused($fieldFocused)
                .onSubmit { Task { await model.quick.apply() } }
                .disabled(model.quick.state == .applying)
                .accessibilityLabel("Label")
            Button("Apply") { Task { await model.quick.apply() } }
                .keyboardShortcut(.defaultAction)
                .disabled(!model.quick.canApply)
        }
    }

    private var labelsRow: some View {
        Button { model.actions.openSettings(.labels) } label: {
            HStack {
                Text("Labels in use")
                Spacer()
                Text(model.labelsInUseText).foregroundStyle(.secondary)
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var storageRow: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Space used: \(StorageSummary.format(model.storage.spaceUsed))")
                if model.storage.cleanUpWarning {
                    Label("\(StorageSummary.format(model.storage.oldImages)) in old images", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .accessibilityLabel("Warning: \(StorageSummary.format(model.storage.oldImages)) in old images")
                } else {
                    Text("\(StorageSummary.format(model.storage.oldImages)) in old images").foregroundStyle(.secondary)
                }
            }
            .font(.callout)
            Spacer()
            Button("Clean Up…") { model.actions.openSettings(.cleanUp) }
        }
        .padding(.vertical, 4)
    }
}

/// A row that acts like a menu item: the title, an optional shortcut on the right, highlighted on hover.
struct MenuRow: View {
    let title: String
    var shortcut: String?
    let action: () -> Void
    @State private var hovering = false
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            HStack {
                Text(title)
                Spacer()
                if let shortcut { Text(shortcut).foregroundStyle(.secondary) }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(RoundedRectangle(cornerRadius: 5).fill(hovering && isEnabled ? Color.accentColor.opacity(0.18) : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

/// One row of the main window's form (spec 019 FR-001): a secondary title, right-aligned in a column `titleWidth`
/// wide, and its value beside it. A value too long for one line is cut at the end with an ellipsis and then, only
/// then, shows in full as a tooltip; before it is cut it may run up to `overhang` into the window's margin, so an
/// ellipsis never stands in for a letter or two that would fit. A `wraps` value takes more lines instead.
struct InfoRow: View {
    let title: String
    let value: String
    let titleWidth: CGFloat
    var dimmed = false
    var wraps = false
    @State private var rowWidth: CGFloat = 0

    static let spacing: CGFloat = 32
    static let overhang: CGFloat = 8

    var body: some View {
        let available = rowWidth - titleWidth - InfoRow.spacing
        let fit = wraps || rowWidth == 0 ? (extend: CGFloat(0), cut: false) : InfoRow.fit(value: value, available: available)
        HStack(alignment: .firstTextBaseline, spacing: InfoRow.spacing) {
            Text(title)
                .foregroundStyle(.secondary)
                .frame(width: titleWidth, alignment: .trailing)
            Text(value)
                .lineLimit(wraps ? nil : 1)
                .truncationMode(.tail)
                .fixedSize(horizontal: false, vertical: wraps)
                .foregroundStyle(dimmed ? .secondary : .primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.trailing, -fit.extend)
                .help(fit.cut ? value : "")
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { rowWidth = $0 }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(value)
    }

    /// Whole in `available`; else whole, running `extend` into the margin, when that is at most `overhang`; else cut.
    static func fit(value: String, available: CGFloat) -> (extend: CGFloat, cut: Bool) {
        let width = measure(value)
        if width <= available { return (0, false) }
        if width <= available + overhang { return (width - available, false) }
        return (0, true)
    }

    static func measure(_ text: String) -> CGFloat {
        let font = NSFont.systemFont(ofSize: NSFont.systemFontSize)
        return ceil((text as NSString).size(withAttributes: [.font: font]).width)
    }
}

/// One red sentence with a warning symbol, so color is not the only cue (FR-027).
struct MessageLine: View {
    let text: String

    var body: some View {
        Label { Text(text).fixedSize(horizontal: false, vertical: true) } icon: { Image(systemName: "exclamationmark.triangle.fill") }
            .font(.callout)
            .foregroundStyle(.red)
            .accessibilityElement(children: .combine)
    }
}
