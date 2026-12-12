import Foundation

extension Store {
    /// The person's label defaults (spec 017): what is stored, or none chosen. Reads only: no lock.
    public func labelDefaults() throws -> LabelDefaults {
        try readManifest().defaults ?? LabelDefaults()
    }

    /// Whether the stored defaults could not be read (FR-012), for `dnm check`.
    public func labelDefaultsUnreadable() throws -> Bool {
        let manifest = try readManifest()
        return manifest.defaultsUnreadable || !(manifest.defaults?.unreadable.isEmpty ?? true)
    }

    /// Stores new defaults in one transaction. Labels are not changed (FR-010).
    public func setLabelDefaults(_ defaults: LabelDefaults) throws {
        try transaction { $0.defaults = defaults }
    }

    /// Back to the built-in defaults (FR-015): stored as set but empty, so an old choice is never carried over again.
    public func resetLabelDefaults() throws {
        try setLabelDefaults(LabelDefaults())
    }

    /// Whether defaults were ever stored in this store (research R6).
    public func hasEverSetLabelDefaults() throws -> Bool {
        try readManifest().defaults != nil
    }
}
