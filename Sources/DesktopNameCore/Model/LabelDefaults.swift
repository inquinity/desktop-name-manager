import Foundation

/// A value that is stored and typed as one word: the spelling `dnm` accepts and prints (spec 017, data-model.md).
public protocol SpelledValue: Equatable, Sendable {
    var spelling: String { get }
    /// Reads a spelling, ignoring case; `nil` when it is not one.
    init?(spelling: String)
}

extension Look: SpelledValue {
    public var spelling: String { rawValue }
    public init?(spelling: String) { self.init(rawValue: spelling.lowercased()) }
}

extension TextColor: SpelledValue {
    public var spelling: String { description }
    public init?(spelling: String) {
        guard let color = try? LabelOptions.parseColor(spelling) else { return nil }
        self = color
    }
}

extension Position: SpelledValue {
    public var spelling: String { rawValue }
    public init?(spelling: String) { self.init(rawValue: spelling.lowercased()) }
}

extension Size: SpelledValue {
    public var spelling: String { rawValue }
    public init?(spelling: String) { self.init(rawValue: spelling.lowercased()) }
}

/// An option that has an automatic choice (style, text color): chosen from the wallpaper, or a fixed value.
/// Stored and typed as `automatic` or the value's own spelling.
public enum Choice<Value: SpelledValue>: Equatable, Sendable, Codable {
    case automatic
    case fixed(Value)

    public var spelling: String {
        switch self {
        case .automatic: "automatic"
        case .fixed(let value): value.spelling
        }
    }

    public init?(spelling: String) {
        if spelling.lowercased() == "automatic" { self = .automatic; return }
        guard let value = Value(spelling: spelling) else { return nil }
        self = .fixed(value)
    }

    /// The value as `LabelOptions` holds it: `nil` for automatic.
    public var value: Value? {
        if case .fixed(let value) = self { return value }
        return nil
    }

    /// The choice that `LabelOptions` means by a value or by `nil` (automatic).
    public init(_ value: Value?) {
        self = value.map(Choice.fixed) ?? .automatic
    }

    public init(from decoder: Decoder) throws {
        let text = try decoder.singleValueContainer().decode(String.self)
        guard let choice = Choice(spelling: text) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Unknown value \"\(text)\"."))
        }
        self = choice
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(spelling)
    }
}

/// What one labeling asked for (spec 017, data-model.md OptionRequest). `nil` means left out: the core chooses it
/// (`DesktopLabeler.resolve`).
public struct OptionRequest: Equatable, Sendable {
    public var style: Choice<Look>?
    public var textColor: Choice<TextColor>?
    public var position: Position?
    public var size: Size?

    public init(style: Choice<Look>? = nil, textColor: Choice<TextColor>? = nil, position: Position? = nil, size: Size? = nil) {
        self.style = style
        self.textColor = textColor
        self.position = position
        self.size = size
    }

    /// Options where `nil` means "left out", as `dnm` and the older callers mean them.
    public init(given options: LabelOptions) {
        self.init(style: options.look.map(Choice.fixed), textColor: options.textColor.map(Choice.fixed),
                  position: options.position, size: options.size)
    }

    /// Options where `nil` style or text color means Automatic, as the editor means them: nothing is left out.
    public init(complete options: LabelOptions) {
        self.init(style: Choice(options.look), textColor: Choice(options.textColor),
                  position: options.position, size: options.size)
    }
}

/// The person's defaults for new labels, one per label store, shared by the app and `dnm` (spec 017). A field that is
/// `nil` was not chosen: the built-in default applies.
public struct LabelDefaults: Equatable, Sendable, Codable {
    public enum Source: String, Sendable, Encodable {
        case app
        case builtIn = "built-in"
    }

    public var style: Choice<Look>?
    public var textColor: Choice<TextColor>?
    public var position: Position?
    public var size: Size?
    /// Entries that were stored but could not be read (FR-012). Never written back.
    public var unreadable: Set<LabelOption> = []

    public init(style: Choice<Look>? = nil, textColor: Choice<TextColor>? = nil, position: Position? = nil, size: Size? = nil) {
        self.style = style
        self.textColor = textColor
        self.position = position
        self.size = size
    }

    /// Nothing chosen.
    public var isEmpty: Bool { style == nil && textColor == nil && position == nil && size == nil }

    /// Where an option's value comes from: chosen in the app, or built in.
    public func source(of option: LabelOption) -> Source {
        let chosen = switch option {
        case .look: style != nil
        case .textColor: textColor != nil
        case .position: position != nil
        case .size: size != nil
        }
        return chosen ? .app : .builtIn
    }

    /// The options a new label gets when nothing is typed: the chosen ones, built in (`nil`) for the rest.
    public var options: LabelOptions {
        LabelOptions(look: style?.value, textColor: textColor?.value, position: position, size: size)
    }

    private enum CodingKeys: String, CodingKey { case style, textColor, position, size }

    /// Each entry is read on its own, so one that cannot be read leaves the others (research R5).
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        func entry<Value: SpelledValue>(_ key: CodingKeys, _ option: LabelOption, as make: (String) -> Value?) -> Value? {
            guard container.contains(key) else { return nil }
            if let text = try? container.decode(String.self, forKey: key), let value = make(text) { return value }
            unreadable.insert(option)
            return nil
        }
        func choice<Value: SpelledValue>(_ key: CodingKeys, _ option: LabelOption) -> Choice<Value>? {
            guard container.contains(key) else { return nil }
            if let text = try? container.decode(String.self, forKey: key), let value = Choice<Value>(spelling: text) { return value }
            unreadable.insert(option)
            return nil
        }
        style = choice(.style, .look)
        textColor = choice(.textColor, .textColor)
        position = entry(.position, .position) { Position(spelling: $0) }
        size = entry(.size, .size) { Size(spelling: $0) }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(style, forKey: .style)
        try container.encodeIfPresent(textColor, forKey: .textColor)
        try container.encodeIfPresent(position?.spelling, forKey: .position)
        try container.encodeIfPresent(size?.spelling, forKey: .size)
    }
}

extension OptionRequest {
    /// Builds a request from the command line's values. Anything omitted is left out; invalid values throw
    /// `.invalidInput` naming the accepted values, `automatic` first (spec 017 FR-006).
    public static func parse(style: String?, color: String?, position: String?, size: String?) throws -> OptionRequest {
        var request = OptionRequest()
        if let style {
            guard let choice = Choice<Look>(spelling: style) else {
                let allowed = (["automatic"] + Look.allCases.map(\.rawValue)).joined(separator: ", ")
                throw DnmError.invalidInput("Unknown style \"\(style)\". Use one of: \(allowed).")
            }
            request.style = choice
        }
        if let color {
            guard let choice = Choice<TextColor>(spelling: color) else {
                throw DnmError.invalidInput("Unknown color \"\(color)\". Use automatic, light, dark, or #RRGGBB.")
            }
            request.textColor = choice
        }
        let options = try LabelOptions.parse(style: nil, color: nil, position: position, size: size)
        request.position = options.position
        request.size = options.size
        return request
    }
}

/// The defaults a label left out would get, each with where it comes from (spec 017 FR-014): `dnm check`, its JSON and
/// the app's Configuration pane read this one value, so they cannot disagree.
public struct DefaultsInEffect: Equatable, Sendable, Encodable {
    public struct Entry: Equatable, Sendable, Encodable {
        /// As `dnm set` spells it: `automatic`, `frosted`, `#FF8000`, `center`, `large`.
        public var value: String
        public var source: LabelDefaults.Source

        public init(value: String, source: LabelDefaults.Source) {
            self.value = value
            self.source = source
        }
    }

    public var style: Entry
    public var textColor: Entry
    public var position: Entry
    public var size: Entry
    /// Options whose stored entry could not be read (the built-in value is shown), in the order above.
    public var unreadable: [LabelOption]

    public init(_ defaults: LabelDefaults) {
        func entry(_ value: String, _ option: LabelOption) -> Entry { Entry(value: value, source: defaults.source(of: option)) }
        style = entry((defaults.style ?? .automatic).spelling, .look)
        textColor = entry((defaults.textColor ?? .automatic).spelling, .textColor)
        position = entry((defaults.position ?? .default).spelling, .position)
        size = entry((defaults.size ?? .default).spelling, .size)
        unreadable = [LabelOption.look, .textColor, .position, .size].filter(defaults.unreadable.contains)
    }

    private enum CodingKeys: String, CodingKey { case style, textColor, position, size }

    /// The line `dnm check` prints: "frosted (chosen in the app), automatic text color (built in), …".
    public var line: String {
        func source(_ entry: Entry) -> String { entry.source == .app ? "chosen in the app" : "built in" }
        let style = self.style.value == "automatic" ? "automatic style" : self.style.value
        return ["\(style) (\(source(self.style)))", "\(textColor.value) text color (\(source(textColor)))",
                "\(position.value) (\(source(position)))", "\(size.value) (\(source(size)))"].joined(separator: ", ")
    }

    /// How an option is named in a sentence.
    public static func name(of option: LabelOption) -> String {
        switch option {
        case .look: "The style"
        case .textColor: "The text color"
        case .position: "The position"
        case .size: "The size"
        }
    }
}
