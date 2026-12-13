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
    /// defaults; when open, `wanted` (if any) is chosen and the edits are kept (FR-002).
    public func open(for wanted: Display?) async {
        displays = readDisplays()
        if isOpen {
            if let wanted, let target = displays.target(for: wanted) { await choose(target) }
            return
        }
        guard let display = displays.target(for: wanted) else { return }
        labelDefaults.reload()
        savedNotice = nil
        let current = try? controller.labeler.currentLabel(on: display)
        let draft = EditorDraft(display: display, currentLabel: current, defaults: controller.newLabelOptions(),
                                actions: EditorActions(
                                    apply: { [controller] display, text, options in _ = try controller.apply(text, options: options, on: display) },
                                    remove: { [controller] display in _ = try controller.remove(on: display) }),
                                previewWidth: previewWidth, chipWidth: chipWidth)
        self.draft = draft
        await draft.load { [controller] in try controller.labeler.previewOrigin(on: display) }
    }

    /// The display chosen in the menu (FR-008).
    public func choose(_ display: Display) async {
        guard let draft, isOpen, display.uuid != draft.display.uuid else { return }
        let current = try? controller.labeler.currentLabel(on: display)
        await draft.switchDisplay(to: display, currentLabel: current) { [controller] in try controller.labeler.previewOrigin(on: display) }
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
        await draft.reload(currentLabel: current) { [controller] in try controller.labeler.previewOrigin(on: display) }
    }

    /// Displays were connected, disconnected or rearranged, or aliases changed. When the chosen display is gone, the
    /// window moves to `windowDisplay` (the one it is on), else the main one, and says so (FR-009).
    public func displaysChanged(windowDisplay: Display?) async {
        let before = displays
        displays = readDisplays()
        guard let draft, isOpen, !displays.contains(draft.display) else { return }
        let goneTitle = before.title(of: draft.display)
        guard let fallback = displays.fallback(goneTitle: goneTitle, windowDisplay: windowDisplay) else { return }
        await choose(fallback.display)
        draft.showNotice(fallback.notice)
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
                                   size: choices.size) else { return }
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
    }
}
