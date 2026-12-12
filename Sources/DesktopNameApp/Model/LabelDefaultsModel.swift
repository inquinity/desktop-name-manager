import DesktopNameCore
import Foundation
import Observation

/// Settings › Defaults (spec 017, contracts/app-ui.md): the defaults for new labels, kept in the label store the app
/// and `dnm` share. Each choice is written at once, in one store transaction; nothing is kept in the app's preferences.
@MainActor
@Observable
public final class LabelDefaultsModel {
    /// What the store holds; `nil` fields are not chosen.
    public private(set) var stored = LabelDefaults()
    /// One sentence when the defaults could not be read or written.
    public private(set) var message: String?

    @ObservationIgnored private let store: Store

    public init(store: Store) {
        self.store = store
        reload()
    }

    /// Reads the store again (it may have changed in another copy of the app, or by a later reset).
    public func reload() {
        do {
            stored = try store.labelDefaults()
            message = nil
        } catch {
            stored = LabelDefaults()
            message = MessageWording.sentence(for: error)
        }
    }

    // MARK: Values shown, built in where not chosen

    public var style: Choice<Look> { stored.style ?? .automatic }
    public var textColor: Choice<TextColor> { stored.textColor ?? .automatic }
    public var position: Position { stored.position ?? .default }
    public var size: Size { stored.size ?? .default }

    /// The options Style and Preview starts on for a Desktop with no label.
    public var effectiveOptions: LabelOptions {
        LabelOptions(look: style.value, textColor: textColor.value, position: position, size: size)
    }

    /// Reset is on only when something is chosen.
    public var canReset: Bool { !stored.isEmpty }

    // MARK: Changing

    public func setStyle(_ choice: Choice<Look>) { change { $0.style = choice } }
    public func setTextColor(_ choice: Choice<TextColor>) { change { $0.textColor = choice } }
    public func setPosition(_ position: Position) { change { $0.position = position } }
    public func setSize(_ size: Size) { change { $0.size = size } }

    /// Back to the built-in defaults (FR-015). Labels are not changed.
    public func reset() {
        do {
            try store.resetLabelDefaults()
            reload()
        } catch {
            message = MessageWording.sentence(for: error)
        }
    }

    /// Changes one entry on what the store holds now, so a change made elsewhere to another entry is kept.
    private func change(_ edit: @escaping (inout LabelDefaults) -> Void) {
        do {
            try store.transaction { manifest in
                var defaults = manifest.defaults ?? LabelDefaults()
                edit(&defaults)
                manifest.defaults = defaults
            }
            reload()
        } catch {
            message = MessageWording.sentence(for: error)
        }
    }
}
