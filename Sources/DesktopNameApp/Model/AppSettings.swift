import DesktopNameCore
import Foundation
import Observation

/// What the menu-bar item shows (FR-010).
public enum MenuBarMode: String, CaseIterable, Sendable {
    case iconAndText, icon, hidden
}

/// The app's settings, kept in its own user defaults (spec 014, contracts/app-settings.md, research R9). `dnm` never
/// reads them. The defaults for new labels moved to the label store in 0.6.0 (spec 017, `LabelDefaultsModel`); the
/// four keys that held them are read once by `carryOverLegacyDefaults` and then removed.
///
/// An unknown or invalid value reads as the default and is not rewritten until the person changes that setting.
@MainActor
@Observable
public final class AppSettings {
    enum Key {
        static let menuBarMode = "menuBarMode"
        static let hotkeyKeyCode = "hotkeyKeyCode"
        static let hotkeyModifiers = "hotkeyModifiers"
        static let editorHotkeyKeyCode = "editorHotkeyKeyCode"
        static let editorHotkeyModifiers = "editorHotkeyModifiers"
        /// 0.5.x only; see `carryOverLegacyDefaults`.
        static let defaultLook = "defaultLook"
        static let defaultColor = "defaultColor"
        static let defaultPosition = "defaultPosition"
        static let defaultSize = "defaultSize"
        static let cleanUpDays = "cleanUpDays"
        static let welcomeShown = "welcomeShown"
    }

    /// The range of `cleanUpDays`.
    public static let cleanUpDaysRange = 1...3650

    @ObservationIgnored private let defaults: UserDefaults

    public var menuBarMode: MenuBarMode {
        didSet { defaults.set(menuBarMode.rawValue, forKey: Key.menuBarMode) }
    }
    /// The main window's hotkey, or none. Set only after it was registered (FR-015); clearing it removes both keys.
    public var hotkey: Shortcut? {
        didSet { Self.write(hotkey, code: Key.hotkeyKeyCode, modifiers: Key.hotkeyModifiers, to: defaults) }
    }
    /// The editor's hotkey ("Style and Preview"), or none; never the same as `hotkey` (FR-014).
    public var editorHotkey: Shortcut? {
        didSet { Self.write(editorHotkey, code: Key.editorHotkeyKeyCode, modifiers: Key.editorHotkeyModifiers, to: defaults) }
    }

    /// The shortcut of one hotkey.
    public func shortcut(for kind: HotkeyKind) -> Shortcut? {
        switch kind {
        case .main: hotkey
        case .editor: editorHotkey
        }
    }

    public func setShortcut(_ shortcut: Shortcut?, for kind: HotkeyKind) {
        switch kind {
        case .main: hotkey = shortcut
        case .editor: editorHotkey = shortcut
        }
    }
    /// The age Clean Up lists by, 1 to 3650 days. A value out of range is kept in range when set.
    public var cleanUpDays: Int {
        didSet {
            let clamped = min(max(cleanUpDays, Self.cleanUpDaysRange.lowerBound), Self.cleanUpDaysRange.upperBound)
            if clamped != cleanUpDays { cleanUpDays = clamped }   // setting it here does not call didSet again
            defaults.set(clamped, forKey: Key.cleanUpDays)
        }
    }
    /// True once the welcome window was dismissed or closed (FR-017a).
    public var welcomeShown: Bool {
        didSet { defaults.set(welcomeShown, forKey: Key.welcomeShown) }
    }

    /// Reads every setting from `defaults` (the app's own domain in the app; a private suite in tests).
    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        menuBarMode = (defaults.string(forKey: Key.menuBarMode)).flatMap(MenuBarMode.init(rawValue:)) ?? .iconAndText
        let main = Self.readHotkey(defaults, code: Key.hotkeyKeyCode, modifiers: Key.hotkeyModifiers)
        hotkey = main
        let editor = Self.readHotkey(defaults, code: Key.editorHotkeyKeyCode, modifiers: Key.editorHotkeyModifiers)
        editorHotkey = editor == main ? nil : editor
        let days = defaults.object(forKey: Key.cleanUpDays) as? Int
        cleanUpDays = days.flatMap { Self.cleanUpDaysRange.contains($0) ? $0 : nil } ?? DesktopLabeler.defaultCleanupDays
        welcomeShown = defaults.object(forKey: Key.welcomeShown) as? Bool ?? false
    }

    // MARK: - Reading

    private static func readHotkey(_ defaults: UserDefaults, code codeKey: String, modifiers modifiersKey: String) -> Shortcut? {
        guard let code = defaults.object(forKey: codeKey) as? Int,
              let modifiers = defaults.object(forKey: modifiersKey) as? Int,
              let keyCode = UInt32(exactly: code), let mask = UInt32(exactly: modifiers) else { return nil }
        let shortcut = Shortcut(keyCode: keyCode, modifiers: mask)
        return shortcut.problem == nil ? shortcut : nil
    }

    private static func write(_ shortcut: Shortcut?, code: String, modifiers: String, to defaults: UserDefaults) {
        if let shortcut {
            defaults.set(Int(shortcut.keyCode), forKey: code)
            defaults.set(Int(shortcut.modifiers), forKey: modifiers)
        } else {
            defaults.removeObject(forKey: code)
            defaults.removeObject(forKey: modifiers)
        }
    }
}

extension AppSettings {
    /// Moves the 0.5.x app's defaults for new labels into the label store, once (spec 017, research R6).
    ///
    /// Copies only into the store at its usual location (not a `DNM_STORE_DIR` store) and only when the store has never
    /// held defaults; a value that cannot be read is left out. The preference keys are removed after the store was
    /// written, and also when the store already holds defaults, so the move is never tried again.
    public static func carryOverLegacyDefaults(from preferences: UserDefaults = .standard, store: Store, usingDefaultLocation: Bool) {
        let keys = [Key.defaultLook, Key.defaultColor, Key.defaultPosition, Key.defaultSize]
        guard usingDefaultLocation, keys.contains(where: { preferences.object(forKey: $0) != nil }) else { return }
        let old = LabelDefaults(style: preferences.string(forKey: Key.defaultLook).flatMap(Choice<Look>.init(spelling:)),
                                textColor: preferences.string(forKey: Key.defaultColor).flatMap(Choice<TextColor>.init(spelling:)),
                                position: preferences.string(forKey: Key.defaultPosition).flatMap(Position.init(spelling:)),
                                size: preferences.string(forKey: Key.defaultSize).flatMap(Size.init(spelling:)))
        do {
            try store.transaction { manifest in
                if manifest.defaults == nil { manifest.defaults = old }
            }
        } catch {
            return   // tried again at the next start
        }
        keys.forEach(preferences.removeObject(forKey:))
    }
}
