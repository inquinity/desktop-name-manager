import Foundation
import Testing
@testable import DesktopNameCore
import DNMTestSupport

/// Spec 017: the stored defaults, their spellings and how a request is resolved (data-model.md).
@Suite struct LabelDefaultsTests {
    private func encoded(_ defaults: LabelDefaults) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return String(decoding: try encoder.encode(defaults), as: UTF8.self)
    }

    private func decoded(_ json: String) throws -> LabelDefaults {
        try JSONDecoder().decode(LabelDefaults.self, from: Data(json.utf8))
    }

    @Test func choicesUseDnmsSpellings() throws {
        #expect(Choice<Look>(spelling: "automatic") == .automatic)
        #expect(Choice<Look>(spelling: "AUTOMATIC") == .automatic)
        #expect(Choice<Look>(spelling: "Halo") == .fixed(.halo))
        #expect(Choice<TextColor>(spelling: "light") == .fixed(.light))
        #expect(Choice<TextColor>(spelling: "#1a2b3c")?.spelling == "#1A2B3C")
        #expect(Choice<Look>(spelling: "glow") == nil)
        #expect(Choice<Look>.fixed(.frosted).spelling == "frosted")
        #expect(Choice<Look>.automatic.value == nil)
    }

    @Test func allFourEncodeAsWordsAndNoneAsAnEmptyObject() throws {
        let all = LabelDefaults(style: .fixed(.frosted), textColor: .automatic, position: .center, size: .large)
        #expect(try encoded(all) == #"{"position":"center","size":"large","style":"frosted","textColor":"automatic"}"#)
        #expect(try decoded(try encoded(all)) == all)
        #expect(try encoded(LabelDefaults()) == "{}")
        #expect(try decoded("{}").isEmpty)
    }

    @Test func anEntryThatCannotBeReadIsNotChosenAndTheOthersStay() throws {
        let defaults = try decoded(#"{"style":"glow","position":"center","size":7}"#)
        #expect(defaults.position == .center)
        #expect(defaults.style == nil && defaults.size == nil)
        #expect(defaults.unreadable == [.look, .size])
        #expect(try encoded(defaults) == #"{"position":"center"}"#)   // unreadable entries are never written back
    }

    @Test func theSourceIsTheAppOnlyForChosenEntries() {
        let defaults = LabelDefaults(style: .automatic, position: .top)
        #expect(defaults.source(of: .look) == .app)
        #expect(defaults.source(of: .position) == .app)
        #expect(defaults.source(of: .textColor) == .builtIn)
        #expect(defaults.source(of: .size) == .builtIn)
        #expect(LabelDefaults.Source.builtIn.rawValue == "built-in")
    }

    // MARK: Resolution (data-model.md)

    @Test func nothingGivenAndNoDefaultsIsAllBuiltIn() {
        let options = DesktopLabeler.resolve(OptionRequest(), keeping: nil, defaults: nil)
        #expect(options == LabelOptions())
        #expect(DesktopLabeler.resolve(OptionRequest(), keeping: nil, defaults: LabelDefaults()) == LabelOptions())
    }

    @Test func defaultsFillWhatIsLeftOutAndAGivenOptionWins() {
        let defaults = LabelDefaults(style: .fixed(.frosted), textColor: .fixed(.light), position: .center, size: .large)
        #expect(DesktopLabeler.resolve(OptionRequest(), keeping: nil, defaults: defaults)
                == LabelOptions(look: .frosted, textColor: .light, position: .center, size: .large))
        #expect(DesktopLabeler.resolve(OptionRequest(size: .small), keeping: nil, defaults: defaults)
                == LabelOptions(look: .frosted, textColor: .light, position: .center, size: .small))
        #expect(DesktopLabeler.resolve(OptionRequest(style: .automatic), keeping: nil, defaults: defaults).look == nil)
        #expect(DesktopLabeler.resolve(OptionRequest(), keeping: nil, defaults: LabelDefaults(style: .automatic)).look == nil)
    }

    @Test func requestsFromOptionsMeanLeftOutOrAutomatic() {
        let options = LabelOptions(look: nil, textColor: .dark, position: .top, size: nil)
        #expect(OptionRequest(given: options) == OptionRequest(textColor: .fixed(.dark), position: .top))
        #expect(OptionRequest(complete: options) == OptionRequest(style: .automatic, textColor: .fixed(.dark), position: .top))
    }

    @Test func theCommandLineAcceptsAutomaticFirst() throws {
        let request = try OptionRequest.parse(style: "Automatic", color: "AUTOMATIC", position: "center", size: nil)
        #expect(request == OptionRequest(style: .automatic, textColor: .automatic, position: .center))
        #expect(try OptionRequest.parse(style: nil, color: nil, position: nil, size: nil) == OptionRequest())
        #expect(throws: DnmError.invalidInput("Unknown style \"glow\". Use one of: automatic, plain, halo, frosted.")) {
            try OptionRequest.parse(style: "glow", color: nil, position: nil, size: nil)
        }
        #expect(throws: DnmError.invalidInput("Unknown color \"teal\". Use automatic, light, dark, or #RRGGBB.")) {
            try OptionRequest.parse(style: nil, color: "teal", position: nil, size: nil)
        }
    }
}

/// Spec 017: format 4 and the stored defaults.
@Suite struct ManifestDefaultsTests {
    func makeStore() throws -> (Store, URL) {
        let dir = try SyntheticImages.temporaryDirectory().appendingPathComponent("store", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return (Store(directory: dir), dir)
    }

    @Test func aFormat3StoreReadsWithoutDefaultsAndIsSavedAs4() throws {
        let (store, dir) = try makeStore()
        defer { try? FileManager.default.removeItem(at: dir.deletingLastPathComponent()) }
        try Data(#"{"schemaVersion": 3, "stamps": [], "changes": [], "aliases": []}"#.utf8).write(to: store.manifestURL)
        #expect(try store.readManifest().defaults == nil)
        #expect(try store.readManifest().schemaVersion == 3)
        try store.transaction { $0.maintenance = nil }
        let saved = try store.readManifest()
        #expect(saved.schemaVersion == 4)
        #expect(saved.defaults == nil)
        #expect(!(try String(contentsOf: store.manifestURL, encoding: .utf8)).contains("defaults"))
    }

    @Test func aFormat5StoreIsRefused() throws {
        let (store, dir) = try makeStore()
        defer { try? FileManager.default.removeItem(at: dir.deletingLastPathComponent()) }
        try Data(#"{"schemaVersion": 5, "stamps": [], "changes": []}"#.utf8).write(to: store.manifestURL)
        #expect(throws: DnmError.newerManifest(found: 5, supported: 4)) { try store.readManifest() }
    }

    @Test func defaultsThatAreNotAnObjectLeaveTheLabelsReadable() throws {
        let (store, dir) = try makeStore()
        defer { try? FileManager.default.removeItem(at: dir.deletingLastPathComponent()) }
        let stamp = Fixtures.stamp()
        try store.transaction { $0.stamps = [stamp] }
        var text = try String(contentsOf: store.manifestURL, encoding: .utf8)
        text = text.replacingOccurrences(of: "\"schemaVersion\"", with: "\"defaults\" : \"oops\",\n  \"schemaVersion\"")
        try Data(text.utf8).write(to: store.manifestURL)

        let manifest = try store.readManifest()
        #expect(manifest.stamps.count == 1)
        #expect(manifest.defaults == LabelDefaults())
        #expect(manifest.defaultsUnreadable)
    }

    @Test func aNullDefaultsValueReadsAsNeverSet() throws {
        let (store, dir) = try makeStore()
        defer { try? FileManager.default.removeItem(at: dir.deletingLastPathComponent()) }
        try Data(#"{"schemaVersion": 4, "stamps": [], "changes": [], "defaults": null}"#.utf8).write(to: store.manifestURL)
        let manifest = try store.readManifest()
        #expect(manifest.defaults == nil && !manifest.defaultsUnreadable)
    }

    @Test func emptyDefaultsAreKeptApartFromNone() throws {
        let (store, dir) = try makeStore()
        defer { try? FileManager.default.removeItem(at: dir.deletingLastPathComponent()) }
        try store.transaction { $0.defaults = LabelDefaults() }
        #expect(try store.readManifest().defaults == LabelDefaults())
        try store.transaction { $0.defaults = LabelDefaults(position: .center) }
        #expect(try store.readManifest().defaults?.position == .center)
        #expect(try store.readManifest().defaultsUnreadable == false)
    }
}
