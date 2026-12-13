import CoreGraphics
import DesktopNameCore
import Foundation
import Observation

/// What the editor does when the person applies or removes (spec 014): one core call each, on the display the editor
/// names when the button is pressed (spec 018 SC-005). The app passes its `LabelingController`; the prototype passes
/// calls on a fake wallpaper system and a temporary store.
public struct EditorActions {
    public var apply: @MainActor (Display, LabelText, LabelOptions) throws -> Void
    public var remove: @MainActor (Display) throws -> Void

    public init(apply: @escaping @MainActor (Display, LabelText, LabelOptions) throws -> Void,
                remove: @escaping @MainActor (Display) throws -> Void) {
        self.apply = apply
        self.remove = remove
    }

    /// For an editor whose display never changes.
    public init(apply: @escaping @MainActor (LabelText, LabelOptions) throws -> Void,
                remove: @escaping @MainActor () throws -> Void) {
        self.init(apply: { _, text, options in try apply(text, options) }, remove: { _ in try remove() })
    }
}

/// The editor's state while it is open (spec 014, data-model.md EditorDraft). Since spec 018 the display it labels can
/// change while it is open, keeping the edits. Dropped on Cancel or close; nothing here is stored.
@MainActor
@Observable
public final class EditorDraft {
    public enum State: Equatable, Sendable {
        case loading, ready, invalid, applying, removing, unsupported, closed
    }

    /// The four style choices, each shown as a small render over this Desktop's wallpaper.
    public enum StyleChoice: Hashable, CaseIterable, Sendable {
        case automatic, plain, halo, frosted

        public var look: Look? {
            switch self {
            case .automatic: nil
            case .plain: .plain
            case .halo: .halo
            case .frosted: .frosted
            }
        }

        public init(_ look: Look?) {
            switch look {
            case nil: self = .automatic
            case .plain?: self = .plain
            case .halo?: self = .halo
            case .frosted?: self = .frosted
            }
        }
    }

    /// The display whose Desktop on screen is previewed and labeled (spec 018: chosen in the window's menu).
    public private(set) var display: Display
    /// The label on that Desktop, if it has one: Remove Label is offered only then, and the window says Apply replaces
    /// it.
    public private(set) var currentLabel: Label?
    /// One sentence about the window itself, such as a disconnected display (spec 018 FR-009); cleared by the next edit.
    public private(set) var notice: String?
    public private(set) var text: String
    public private(set) var style: StyleChoice
    /// nil is Automatic.
    public private(set) var color: TextColor?
    public private(set) var position: Position
    public private(set) var size: Size
    public private(set) var state: State = .loading
    /// One sentence under the field, or none (FR-008, FR-009).
    public private(set) var message: String?
    /// The latest preview, or the bare wallpaper while the text is empty.
    public private(set) var preview: CGImage?
    public private(set) var chips: [StyleChoice: CGImage] = [:]
    /// What Automatic picks for this spot, as the latest render chose it.
    public private(set) var automaticLook: Look?
    /// How long the latest preview took to render (prototype spike S2).
    public private(set) var lastRenderSeconds: Double?

    @ObservationIgnored private let actions: EditorActions
    @ObservationIgnored private var source: PreviewSource?
    @ObservationIgnored private var chipSource: PreviewSource?
    @ObservationIgnored private var generation = 0
    /// Counts loads, so a picture that arrives after a newer switch or reload is dropped.
    @ObservationIgnored private var loadGeneration = 0
    @ObservationIgnored private var origin: PreviewOrigin?
    /// Counts pictures, so a render of a previous display's or Desktop's picture is never shown.
    @ObservationIgnored private var sourceGeneration = 0
    /// True once Apply or Remove changed the Desktop; false when the editor was cancelled.
    public private(set) var changed = false
    /// True while a preview is being rendered (tests wait on it).
    public private(set) var isRendering = false
    @ObservationIgnored public let previewWidth: Int
    @ObservationIgnored public let chipWidth: Int

    /// What the editor starts with for a Desktop: its label's text and look, or no text and the defaults for new labels.
    struct Start: Equatable {
        var text: String
        var style: StyleChoice
        var color: TextColor?
        var position: Position
        var size: Size

        init(text: String, style: StyleChoice, color: TextColor?, position: Position, size: Size) {
            (self.text, self.style, self.color, self.position, self.size) = (text, style, color, position, size)
        }

        init(label: Label?, defaults: LabelOptions) {
            if let label {
                text = label.text.value
                style = label.automatic.contains(.look) ? .automatic : StyleChoice(label.look)
                color = label.automatic.contains(.textColor) ? nil : label.textColor
                position = label.position
                size = label.size
            } else {
                text = ""
                style = StyleChoice(defaults.look)
                color = defaults.textColor
                position = defaults.position ?? .default
                size = defaults.size ?? .default
            }
        }
    }

    /// What the editor started with for the Desktop it labels now; the draft is untouched while it still equals it.
    @ObservationIgnored private var start: Start

    /// Options start from the Desktop's label when it has one, else from `defaults` (the defaults for new labels).
    public init(display: Display, currentLabel: Label?, defaults: LabelOptions, actions: EditorActions,
                previewWidth: Int = 800, chipWidth: Int = 240) {
        self.display = display
        self.currentLabel = currentLabel
        self.actions = actions
        self.previewWidth = previewWidth
        self.chipWidth = chipWidth
        let start = Start(label: currentLabel, defaults: defaults)
        self.start = start
        text = start.text
        style = start.style
        color = start.color
        position = start.position
        size = start.size
    }

    /// True while the text and every option equal what the editor started with for this Desktop: the person is
    /// browsing, so another display or Desktop shows its own label (spec 018 FR-008, Session 2026-12-13). Typing a
    /// character and deleting it is untouched again.
    public var isUntouched: Bool {
        Start(text: text, style: style, color: color, position: position, size: size) == start
    }

    /// Takes on the start of the Desktop now shown when nothing was edited; keeps the edits otherwise. Either way that
    /// start is what later edits are compared with.
    private func follow(_ next: Start) {
        if isUntouched {
            text = next.text
            style = next.style
            color = next.color
            position = next.position
            size = next.size
        }
        start = next
    }

    // MARK: - Opening

    /// Loads the Desktop's picture once (the image `setLabel` would stamp). `makeOrigin` runs here, on the main actor
    /// (it reads the wallpaper system); the picture is then loaded and composed off the main thread, and the editor
    /// stays in `loading` until it arrives (up to about 170 ms on a 5K display). A wallpaper the app will not label
    /// leaves the editor in `unsupported`, with its sentence and no Apply.
    public func load(_ makeOrigin: () throws -> PreviewOrigin) async {
        let width = previewWidth
        loadGeneration += 1
        let wanted = loadGeneration
        do {
            let origin = try makeOrigin()
            self.origin = origin
            let source = try await Task.detached(priority: .userInitiated) {
                try DesktopLabeler.previewSource(from: origin, maxPixelWidth: width)
            }.value
            guard state == .loading, wanted == loadGeneration else { return }   // closed or superseded meanwhile
            self.source = source
            chipSource = source.scaled(toWidth: chipWidth)
            preview = source.image
            state = .ready
            validate()
            scheduleRender()
        } catch {
            guard state == .loading, wanted == loadGeneration else { return }
            origin = nil
            state = .unsupported
            message = MessageWording.sentence(for: error)
        }
    }

    // MARK: - Another display or Desktop (spec 018)

    /// True while a switch or reload may start: not while applying or removing, and not once closed.
    private var canReload: Bool { state != .applying && state != .removing && state != .closed }

    /// Labels `display` from now on (FR-008): untouched, the editor shows that display's label (or the defaults);
    /// edited, it keeps the text and every option. The preview shows its Desktop's wallpaper once loaded.
    public func switchDisplay(to display: Display, currentLabel: Label?, defaults: LabelOptions,
                              origin makeOrigin: () throws -> PreviewOrigin) async {
        guard canReload else { return }
        self.display = display
        notice = nil
        follow(Start(label: currentLabel, defaults: defaults))
        await restart(currentLabel: currentLabel, makeOrigin)
    }

    /// The Desktop on screen of the same display may have changed (a Space switch, FR-016, or a label set elsewhere):
    /// reads it again: untouched, the editor shows that Desktop's label; edited, it keeps the edits. Nothing changes on
    /// screen when it makes the same picture and has the same label.
    public func reload(currentLabel: Label?, defaults: LabelOptions, origin makeOrigin: () throws -> PreviewOrigin) async {
        guard canReload else { return }
        let fresh = try? makeOrigin()
        if let fresh, let origin, fresh.makesSamePicture(as: origin), currentLabel == self.currentLabel { return }
        if fresh == nil, origin == nil, currentLabel == self.currentLabel { return }   // still unsupported
        follow(Start(label: currentLabel, defaults: defaults))
        await restart(currentLabel: currentLabel, makeOrigin)
    }

    private func restart(currentLabel: Label?, _ makeOrigin: () throws -> PreviewOrigin) async {
        self.currentLabel = currentLabel
        sourceGeneration += 1
        source = nil
        chipSource = nil
        chips = [:]
        preview = nil   // the spinner, not another Desktop's picture, until this one is read
        automaticLook = nil
        message = nil
        state = .loading
        await load(makeOrigin)
    }

    /// Shows one sentence about the window (FR-009) until the next edit.
    public func showNotice(_ sentence: String) { notice = sentence }

    /// "Replaces ‘Mail’." when the chosen Desktop has a label (spec 018 FR-008).
    public var replaces: String? {
        currentLabel.map { "Replaces \u{2018}\($0.text.value)\u{2019}." }
    }

    // MARK: - Editing

    /// The text as typed or pasted. Line breaks and control characters are left out (prototype review round 3), so
    /// they never need a message.
    public func setText(_ raw: String) {
        let cleaned = Self.cleaned(raw)
        guard cleaned != text else { return }
        text = cleaned
        notice = nil
        validate()
        scheduleRender()
    }

    public func setStyle(_ choice: StyleChoice) { style = choice; notice = nil; scheduleRender() }
    public func setColor(_ value: TextColor?) { color = value; notice = nil; scheduleRender() }
    public func setPosition(_ value: Position) { position = value; notice = nil; scheduleRender() }
    public func setSize(_ value: Size) { size = value; notice = nil; scheduleRender() }

    /// The options as the core takes them.
    public var options: LabelOptions {
        LabelOptions(look: style.look, textColor: color, position: position, size: size)
    }

    public var canApply: Bool { state == .ready }
    public var canRemove: Bool { currentLabel != nil && (state == .ready || state == .invalid || state == .unsupported) }

    /// Line breaks and the characters `LabelText` refuses (control and text-direction characters) are dropped.
    static func cleaned(_ raw: String) -> String {
        let kept = raw.unicodeScalars.filter { scalar in
            !TerminalText.isUnsafe(scalar) && !Character(scalar).isNewline
        }
        return String(String.UnicodeScalarView(kept))
    }

    private func validate() {
        guard state == .ready || state == .invalid else { return }
        if text.trimmingCharacters(in: .whitespaces).isEmpty {
            state = .invalid
            message = nil   // an empty field turns Apply off without a word
            return
        }
        do {
            _ = try LabelText(text)
            state = .ready
            message = nil
        } catch {
            state = .invalid
            message = MessageWording.sentence(for: error)
        }
    }

    // MARK: - Applying

    /// Applies once; a second press while applying does nothing. The working state is drawn before the change starts
    /// (research R7). On failure the editor stays open with the sentence, and the Desktop is as it was.
    public func apply() async {
        guard state == .ready, let labelText = try? LabelText(text) else { return }
        state = .applying
        await Working.drawn()
        guard state == .applying else { return }   // closed meanwhile: no change
        do {
            try actions.apply(display, labelText, options)
            changed = true
            state = .closed
        } catch {
            guard state == .applying else { return }
            state = .ready
            message = MessageWording.sentence(for: error)
        }
    }

    public func remove() async {
        guard canRemove else { return }
        let before = state
        state = .removing
        await Working.drawn()
        guard state == .removing else { return }
        do {
            try actions.remove(display)
            changed = true
            state = .closed
        } catch {
            state = before
            message = MessageWording.sentence(for: error)
        }
    }

    public func cancel() { state = .closed }

    // MARK: - Preview

    /// Renders off the main thread. Changes while a render runs are coalesced: when it finishes, only the newest
    /// request is rendered.
    private func scheduleRender() {
        generation += 1
        guard source != nil, !isRendering else { return }
        startRender()
    }

    private func startRender() {
        guard let source, let chipSource else { return }
        let wanted = generation
        let picture = sourceGeneration
        let labelText = try? LabelText(text)
        let options = self.options
        let previewWidth = self.previewWidth, chipWidth = self.chipWidth
        isRendering = true
        Task {
            let result = await Task.detached(priority: .userInitiated) {
                Self.render(text: labelText, options: options, source: source, chipSource: chipSource,
                            previewWidth: previewWidth, chipWidth: chipWidth)
            }.value
            self.finish(result, generation: wanted, picture: picture)
        }
    }

    private func finish(_ result: RenderResult, generation rendered: Int, picture: Int) {
        isRendering = false
        guard state != .closed else { return }   // the editor closed meanwhile: nothing to show
        guard picture == sourceGeneration else {   // made from a picture since replaced: render the new one, if read
            if source != nil { startRender() }
            return
        }
        if rendered == generation {
            preview = result.preview
            chips = result.chips
            automaticLook = result.automaticLook
            lastRenderSeconds = result.seconds
        } else {
            startRender()   // something changed meanwhile: render the newest request
        }
    }

    struct RenderResult: @unchecked Sendable {
        var preview: CGImage?
        var chips: [StyleChoice: CGImage]
        var automaticLook: Look?
        var seconds: Double
    }

    nonisolated static func render(text: LabelText?, options: LabelOptions, source: PreviewSource, chipSource: PreviewSource,
                                   previewWidth: Int, chipWidth: Int) -> RenderResult {
        let started = Date()
        guard let text else {
            return RenderResult(preview: source.image, chips: [:], automaticLook: nil, seconds: Date().timeIntervalSince(started))
        }
        let main = try? LabelPreview.render(PreviewRequest(text: text, options: options, maxPixelWidth: previewWidth), source: source)
        let seconds = Date().timeIntervalSince(started)
        var chips: [StyleChoice: CGImage] = [:]
        var automaticLook: Look?
        for choice in StyleChoice.allCases {
            var chipOptions = options
            chipOptions.look = choice.look
            if let chip = try? LabelPreview.render(PreviewRequest(text: text, options: chipOptions, maxPixelWidth: chipWidth),
                                                   source: chipSource) {
                chips[choice] = chip.image
                if choice == .automatic { automaticLook = chip.label.look }
            }
        }
        return RenderResult(preview: main?.image ?? source.image, chips: chips, automaticLook: automaticLook, seconds: seconds)
    }
}
