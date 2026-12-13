import DesktopNameCore
import Foundation
import Observation

/// The Settings window's panes, in sidebar order (contracts/app-ui.md §Settings window).
public enum SettingsPane: String, CaseIterable, Hashable, Sendable {
    case general, defaults, cleanUp, configuration, displays, labels, about

    public var title: String {
        switch self {
        case .general: "General"
        case .defaults: "Defaults"
        case .cleanUp: "Clean Up"
        case .configuration: "Configuration"
        case .displays: "Displays"
        case .labels: "Labels"
        case .about: "About"
        }
    }

    public var symbol: String {
        switch self {
        case .general: "gearshape"
        case .defaults: "slider.horizontal.3"
        case .cleanUp: "trash"
        case .configuration: "info.circle"
        case .displays: "display"
        case .labels: "tag"
        case .about: "questionmark.circle"
        }
    }
}

/// What the main window's items do outside it: the presenter opens the editor in the same panel, the Settings window
/// at a pane, or quits; and closes the panel.
public struct MainWindowActions {
    public var openEditor: @MainActor () -> Void
    public var openSettings: @MainActor (SettingsPane) -> Void
    public var quit: @MainActor () -> Void
    public var close: @MainActor () -> Void

    public init(openEditor: @escaping @MainActor () -> Void, openSettings: @escaping @MainActor (SettingsPane) -> Void,
                quit: @escaping @MainActor () -> Void, close: @escaping @MainActor () -> Void) {
        self.openEditor = openEditor
        self.openSettings = openSettings
        self.quit = quit
        self.close = close
    }
}

/// The main window for one display (spec 014, contracts/app-ui.md §Main window): its label, the quick label field,
/// Remove and Undo, and the counts and sizes, read when it opens.
@MainActor
@Observable
public final class MainWindowModel {
    public let display: Display
    public private(set) var state: MenuBarState
    public private(set) var storage: StorageSummary
    public private(set) var quick: QuickLabel
    /// The defaults for new labels, read when the window opens and when the store changes (spec 019 FR-001).
    public private(set) var newLabelOptions: LabelOptions
    /// One sentence after a Remove or Undo failed.
    public private(set) var message: String?
    public private(set) var working = false
    /// True once the main window closed; nothing more is changed from it.
    public private(set) var closed = false

    @ObservationIgnored private let controller: LabelingController
    /// Counts Undo offers, so only the newest one's timer hides the button.
    @ObservationIgnored private var undoGeneration = 0
    @ObservationIgnored private var undoTimer: Task<Void, Never>?
    @ObservationIgnored private let settings: AppSettings
    @ObservationIgnored public let actions: MainWindowActions

    public init(display: Display, controller: LabelingController, settings: AppSettings, actions: MainWindowActions) {
        self.display = display
        self.controller = controller
        self.settings = settings
        self.actions = actions
        let state = MenuBarState.read(for: display, controller: controller)
        self.state = state
        storage = (try? StorageSummary.read(controller.labeler, days: settings.cleanUpDays)) ?? .empty
        quick = Self.makeQuick(display: display, label: state.currentLabel, controller: controller)
        newLabelOptions = controller.newLabelOptions()
        scheduleUndoEnd()
    }

    /// Hides the Undo button when its time in the window ends, a second before the store's (UndoOffer.margin), so the
    /// button is gone before a click on it could be refused. An Undo already pressed goes ahead: it is in time.
    private func scheduleUndoEnd() {
        undoGeneration += 1
        undoTimer?.cancel()   // one timer at a time: each store change replaces the last
        guard let offer = state.undo else { return }
        let generation = undoGeneration
        let delay = max(0, offer.hidesAt.timeIntervalSince(controller.labeler.now))
        undoTimer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled, let self, generation == self.undoGeneration else { return }
            self.undoEnded()
        }
    }

    /// Whole seconds until the Undo button goes (spec 019): shown beside it.
    public func undoSecondsLeft() -> Int {
        guard let offer = state.undo else { return 0 }
        return max(0, Int(offer.hidesAt.timeIntervalSince(controller.labeler.now).rounded(.up)))
    }

    /// The Undo button's time is up: hide it, unless an Undo is under way.
    func undoEnded() {
        guard !working, state.undo != nil else { return }
        state.undo = nil
    }

    private static func makeQuick(display: Display, label: Label?, controller: LabelingController) -> QuickLabel {
        QuickLabel(display: display, currentLabel: label) { text, request in
            try controller.apply(text, request: request, on: display)
        }
    }

    /// The store changed (an app run, `dnm`, or another copy): read the label and Undo again. Reads only. The field is
    /// rebuilt only if the label changed and nothing was typed.
    public func storeChanged() {
        let fresh = MenuBarState.read(for: display, controller: controller)
        newLabelOptions = controller.newLabelOptions()
        let untouched = quick.text == (state.currentLabel?.text.value ?? "")
        state = fresh
        scheduleUndoEnd()
        if untouched, fresh.currentLabel != quick.currentLabel, quick.state != .applying, quick.state != .closed {
            quick = Self.makeQuick(display: display, label: fresh.currentLabel, controller: controller)
        }
    }

    /// The main window closed (a click outside, Escape, or another page): a pending change is not made.
    public func close() {
        closed = true
        quick.close()
    }

    public func remove() async {
        await change { try self.controller.remove(on: self.display) }
    }

    public func undo() async {
        guard state.undo != nil else { return }   // its time ended
        await change { try self.controller.undo(on: self.display) }
    }

    private func change(_ body: @MainActor () throws -> Void) async {
        guard !working else { return }
        working = true
        await Working.drawn()
        guard !closed else { working = false; return }   // the main window closed meanwhile
        do {
            try body()
            message = nil
            working = false
            actions.close()
        } catch {
            message = MessageWording.sentence(for: error)
            working = false
            storeChanged()
        }
    }

    /// How a label applied from the field will look (spec 019 FR-001): the label's own look on a labeled Desktop, since
    /// new text keeps it, else the defaults. For example "Frosted, light text, large".
    public var formatLine: String {
        if let label = state.currentLabel {
            return Self.formatLine(look: label.automatic.contains(.look) ? nil : label.look,
                                   color: label.automatic.contains(.textColor) ? nil : label.textColor,
                                   size: label.size)
        }
        return Self.formatLine(look: newLabelOptions.look, color: newLabelOptions.textColor,
                               size: newLabelOptions.size ?? .default)
    }

    /// Style, text color and size; not the position, which the Desktop itself shows (spec 019 FR-001).
    static func formatLine(look: Look?, color: TextColor?, size: Size) -> String {
        let style = look.map { $0.rawValue.capitalized } ?? "Automatic style"
        let text = switch color {
        case nil: "automatic text color"
        case .light?: "light text"
        case .dark?: "dark text"
        case let custom?: "\(custom.spelling) text"
        }
        return "\(style), \(text), \(size.rawValue)"
    }

    /// The text to carry into Style and Preview (spec 019 FR-003): what was typed, when it differs from the label's own
    /// and is not blank; else nil, and Style and Preview starts as it always has.
    public var textForStyleAndPreview: String? {
        let typed = quick.text
        guard !typed.trimmingCharacters(in: .whitespaces).isEmpty, typed != state.currentLabel?.text.value else { return nil }
        return typed
    }

    /// "4 on 2 displays".
    public var labelsInUseText: String {
        let labels = storage.labelsInUse, displays = storage.displaysWithLabels
        return "\(labels) on \(displays) display\(displays == 1 ? "" : "s")"
    }
}
