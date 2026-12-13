import DesktopNameCore
import Foundation
import Observation

/// The one Style and Preview window's state (spec 018): its draft, the displays it can label, and "Use as Defaults".
/// The window controller in the app target turns opening requests, Space switches and display changes into calls
/// here; the decisions are made here so they can be tested with the fake wallpaper system.
@MainActor
@Observable
public final class EditorSession {
    /// The edits while the window is open; nil while it is closed.
    public private(set) var draft: EditorDraft?
    public private(set) var displays: EditorDisplays
    /// "Saved as defaults." for a few seconds after "Use as Defaults" (FR-013).
    public private(set) var savedNotice: String?
    /// The sentence when "Use as Defaults" could not save.
    public private(set) var defaultsFailure: String?

    public let labelDefaults: LabelDefaultsModel
    @ObservationIgnored private let controller: LabelingController
    @ObservationIgnored private let readDisplays: @MainActor () -> EditorDisplays
    @ObservationIgnored private let previewWidth: Int
    @ObservationIgnored private let chipWidth: Int
    @ObservationIgnored private var noticeGeneration = 0
    /// How long "Saved as defaults." stays.
    @ObservationIgnored private let savedNoticeSeconds: Double

    public init(controller: LabelingController, labelDefaults: LabelDefaultsModel,
                readDisplays: @escaping @MainActor () -> EditorDisplays, previewWidth: Int = 800, chipWidth: Int = 240,
                savedNoticeSeconds: Double = 3) {
        self.savedNoticeSeconds = savedNoticeSeconds
        self.controller = controller
        self.labelDefaults = labelDefaults
        self.readDisplays = readDisplays
        self.previewWidth = previewWidth
        self.chipWidth = chipWidth
        displays = readDisplays()
    }

    /// True while a draft is open.
    public var isOpen: Bool { draft.map { $0.state != .closed } ?? false }

    /// Every way in (FR-010): a fresh draft for `wanted` when closed, starting from the Desktop's label or the
    /// defaults, and from `text` when given (typed in the main window, spec 019 FR-003); when open, `wanted` (if any)
    /// is chosen and the edits are kept (FR-002).
    /// The draft exists when this returns, so the window can show it while its picture loads; the returned task
    /// finishes once the picture is read.
    @discardableResult
    public func open(for wanted: Display?, text: String? = nil) -> Task<Void, Never> {
        displays = readDisplays()
        if isOpen {
            guard let wanted, let target = displays.target(for: wanted) else { return Task {} }
            return Task { await choose(target) }
        }
        guard let display = displays.target(for: wanted) else { return Task {} }
        labelDefaults.reload()
        savedNotice = nil
        defaultsFailure = nil
        let current = try? controller.labeler.currentLabel(on: display)
        let draft = EditorDraft(display: display, currentLabel: current, defaults: controller.newLabelOptions(),
                                actions: EditorActions(
                                    apply: { [controller] display, text, options in _ = try controller.apply(text, options: options, on: display) },
                                    remove: { [controller] display in _ = try controller.remove(on: display) }),
                                previewWidth: previewWidth, chipWidth: chipWidth)
        self.draft = draft
        if let text { draft.setText(text) }
        return Task { [controller] in await draft.load { try controller.labeler.previewOrigin(on: display) } }
    }

    /// The display chosen in the menu (FR-008).
    public func choose(_ display: Display) async {
        guard let draft, isOpen, display.uuid != draft.display.uuid else { return }
        let current = try? controller.labeler.currentLabel(on: display)
        await draft.switchDisplay(to: display, currentLabel: current, defaults: controller.newLabelOptions()) { [controller] in try controller.labeler.previewOrigin(on: display) }
    }

    /// The editor hotkey while open (FR-011): the next display in the menu; with no menu, nothing changes.
    public func chooseNext() async {
        displays = readDisplays()
        guard let draft, isOpen, let next = displays.next(after: draft.display) else { return }
        await choose(next)
    }

    /// The Desktop on screen or the store may have changed (a Space switch, FR-016, or a label set elsewhere): read
    /// the chosen display's Desktop again, keeping the edits.
    public func refresh() async {
        guard let draft, isOpen else { return }
        let display = draft.display
        let current = try? controller.labeler.currentLabel(on: display)
        await draft.reload(currentLabel: current, defaults: controller.newLabelOptions()) { [controller] in try controller.labeler.previewOrigin(on: display) }
    }

    /// Displays were connected, disconnected or rearranged, or aliases changed. When the chosen display is gone, the
    /// window moves to `windowDisplay` (the one it is on), else the main one, and says so (FR-009). When it is still
    /// connected but no longer labeled on its own (Desktops span the displays and the main display changed), the
    /// window moves to the display now labeled, without a notice.
    public func displaysChanged(windowDisplay: Display?) async {
        let before = displays
        displays = readDisplays()
        guard let draft, isOpen, !displays.contains(draft.display) else { return }
        let connected = displays.entries.contains { $0.display.uuid == draft.display.uuid }
        if connected {
            if let target = displays.target(for: draft.display) { await choose(target) }
            return
        }
        let goneTitle = before.title(of: draft.display)
        guard let fallback = displays.fallback(goneTitle: goneTitle, windowDisplay: windowDisplay) else { return }
        await choose(fallback.display)
        // Only when it did move: an Apply or Remove under way keeps its display, and saying it moved would be false.
        if draft.display.uuid == fallback.display.uuid { draft.showNotice(fallback.notice) }
    }

    // MARK: - Use as Defaults (FR-013)

    /// The draft's four choices as the defaults store them.
    private var draftChoices: (style: Choice<Look>, textColor: Choice<TextColor>, position: Position, size: Size)? {
        guard let draft else { return nil }
        return (draft.style.look.map(Choice.fixed) ?? .automatic, draft.color.map(Choice.fixed) ?? .automatic,
                draft.position, draft.size)
    }

    /// Off while the four already equal the defaults in effect.
    public var canUseAsDefaults: Bool {
        guard isOpen, let choices = draftChoices else { return false }
        return !labelDefaults.matches(style: choices.style, textColor: choices.textColor, position: choices.position,
                                      size: choices.size)
    }

    /// Saves the style, color, position and size (not the text) as the label defaults, in one change.
    public func useAsDefaults() {
        guard canUseAsDefaults, let choices = draftChoices else { return }
        guard labelDefaults.setAll(style: choices.style, textColor: choices.textColor, position: choices.position,
                                   size: choices.size) else {
            defaultsFailure = labelDefaults.message
            savedNotice = nil
            return
        }
        defaultsFailure = nil
        noticeGeneration += 1
        let shown = noticeGeneration
        savedNotice = "Saved as defaults."
        let seconds = savedNoticeSeconds
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard let self, self.noticeGeneration == shown else { return }
            self.savedNotice = nil
        }
    }

    /// The window closed (Apply, Cancel, Escape or its close button): the draft is dropped with no change.
    public func closed() {
        if let draft, draft.state != .closed { draft.cancel() }
        draft = nil
        savedNotice = nil
        defaultsFailure = nil
    }
}
