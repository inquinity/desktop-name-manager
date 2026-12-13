import CoreGraphics
import DesktopNameCore

/// The displays Style and Preview can label, as its header shows them (spec 018 FR-006, FR-007, FR-009, FR-011;
/// data-model.md EditorDisplays). Made from the connected displays with their frames on screen, the aliases and
/// whether "Displays have separate Spaces" is on; recomputed when displays change.
public struct EditorDisplays: Equatable, Sendable {
    public struct Entry: Equatable, Sendable, Identifiable {
        public var display: Display
        /// The first of the display's aliases in use, else its name as macOS shows it.
        public var title: String
        public var id: String { display.uuid }
    }

    /// Left to right by frame; where two share a left edge, the higher one first (as `ScreenOrder`).
    public let entries: [Entry]
    public let separateSpaces: Bool

    public init(displays: [(display: Display, frame: CGRect)], aliases: [DisplayAlias], separateSpaces: Bool) {
        let connected = displays.map(\.display)
        entries = displays.sorted {
            $0.frame.minX != $1.frame.minX ? $0.frame.minX < $1.frame.minX : $0.frame.maxY > $1.frame.maxY
        }.map { pair in
            Entry(display: pair.display,
                  title: DisplayResolver.activeAliases(of: pair.display, in: aliases, displays: connected).first ?? pair.display.name)
        }
        self.separateSpaces = separateSpaces
    }

    public static func == (lhs: EditorDisplays, rhs: EditorDisplays) -> Bool {
        lhs.entries == rhs.entries && lhs.separateSpaces == rhs.separateSpaces
    }

    /// A menu with two or more displays whose Desktops are separate; otherwise the one display labeled, as text.
    public var isMenu: Bool { entries.count >= 2 && separateSpaces }

    /// The display a request for `wanted` labels: itself when listed and Desktops are separate; with one Desktop
    /// across the displays, the main display, as `dnm` does (spec 010); nil when nothing is connected.
    public func target(for wanted: Display?) -> Display? {
        MenuBarState.targetDisplay(chosen: wanted, displays: entries.map(\.display), separateSpaces: separateSpaces)
    }

    /// How the header names `display`.
    public func title(of display: Display) -> String {
        entries.first { $0.display.uuid == display.uuid }?.title ?? display.name
    }

    /// The display after `display` for the editor hotkey, wrapping; nil when the header is not a menu.
    public func next(after display: Display) -> Display? {
        guard isMenu, let index = entries.firstIndex(where: { $0.display.uuid == display.uuid }) else { return nil }
        return entries[(index + 1) % entries.count].display
    }

    /// True when `display` is still connected (and labelable on its own).
    public func contains(_ display: Display) -> Bool {
        target(for: display)?.uuid == display.uuid
    }

    /// Where the window goes when its display is no longer available: the display the window is on, else the main
    /// one, with the sentence it shows (FR-009). Nil when nothing is connected.
    public func fallback(goneTitle: String, windowDisplay: Display?) -> (display: Display, notice: String)? {
        guard let target = target(for: windowDisplay) else { return nil }
        return (target, "\(goneTitle) was disconnected.")
    }
}
