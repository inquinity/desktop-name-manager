@testable import DesktopNameApp
import DesktopNameCore
import DNMTestSupport
import Foundation
import Testing

/// Settings › Defaults (spec 017, contracts/app-ui.md): the pane's model over the shared label store.
@MainActor
@Suite struct LabelDefaultsModelTests {
    @Test func nothingChosenShowsTheBuiltInValues() throws {
        let rig = try AppRig()
        let model = LabelDefaultsModel(store: rig.store)
        #expect(model.style == .automatic && model.textColor == .automatic)
        #expect(model.position == .bottomLeft && model.size == .medium)
        #expect(!model.canReset && model.message == nil)
        #expect(model.effectiveOptions == LabelOptions(position: .bottomLeft, size: .medium))
    }

    @Test func eachChoiceIsSavedAtOnceInTheStore() throws {
        let rig = try AppRig()
        let model = LabelDefaultsModel(store: rig.store)
        model.setStyle(.fixed(.frosted))
        model.setTextColor(.fixed(.custom(red: 1, green: 0.5, blue: 0)))
        model.setPosition(.center)
        model.setSize(.large)
        let stored = try rig.store.labelDefaults()
        #expect(stored.style == .fixed(.frosted) && stored.position == .center && stored.size == .large)
        #expect(stored.textColor?.spelling == "#FF8000")
        #expect(model.canReset)
        #expect(model.effectiveOptions.look == .frosted && model.effectiveOptions.position == .center)
        model.setStyle(.automatic)
        #expect(try rig.store.labelDefaults().style == .automatic)   // chosen as Automatic, not removed
    }

    @Test func resetStoresNothingChosen() throws {
        let rig = try AppRig()
        let model = LabelDefaultsModel(store: rig.store)
        model.setSize(.small)
        model.reset()
        #expect(try rig.store.labelDefaults().isEmpty)
        #expect(try rig.store.hasEverSetLabelDefaults())
        #expect(!model.canReset && model.size == .medium)
    }

    @Test func reloadShowsAChangeMadeElsewhere() throws {
        let rig = try AppRig()
        let model = LabelDefaultsModel(store: rig.store)
        try rig.store.setLabelDefaults(LabelDefaults(position: .top))
        #expect(model.position == .bottomLeft)
        model.reload()
        #expect(model.position == .top)
    }

    @Test func aChangeKeepsAnotherEntryWrittenElsewhere() throws {
        let rig = try AppRig()
        let model = LabelDefaultsModel(store: rig.store)
        try rig.store.setLabelDefaults(LabelDefaults(size: .large))   // another copy, after this pane was read
        model.setPosition(.right)
        #expect(try rig.store.labelDefaults() == LabelDefaults(position: .right, size: .large))
    }

    @Test func anUnreadableEntryShowsTheBuiltInValueAndAChoiceReplacesIt() throws {
        let rig = try AppRig()
        try FileManager.default.createDirectory(at: rig.store.directory, withIntermediateDirectories: true)
        let json = #"{"schemaVersion": 4, "stamps": [], "changes": [], "defaults": {"style": "glow", "size": "large"}}"#
        try Data(json.utf8).write(to: rig.store.manifestURL)
        let model = LabelDefaultsModel(store: rig.store)
        #expect(model.style == .automatic && model.size == .large)
        model.setStyle(.fixed(.halo))
        #expect(try rig.store.labelDefaults() == LabelDefaults(style: .fixed(.halo), size: .large))
    }

    /// Spec 017 FR-001: Defaults comes directly after General.
    @Test func theDefaultsPaneFollowsGeneral() {
        #expect(SettingsPane.allCases == [.general, .defaults, .cleanUp, .configuration, .displays, .labels, .about])
        #expect(SettingsPane.defaults.title == "Defaults")
    }

    @Test func showingThePaneReadsTheStoreAgain() throws {
        let rig = try AppRig()
        let model = SettingsModel(settings: rig.settings(), labeler: rig.labeler, loginItem: FakeLoginItem(),
                                  hotkey: HotkeySetting(settings: rig.settings(), registrar: FakeRegistrar()),
                                  machine: { AboutConfigurationTests.machine })
        try rig.store.setLabelDefaults(LabelDefaults(size: .small))
        model.show(.defaults)
        #expect(model.labelDefaults.size == .small)
    }
}

/// Spec 017 FR-014: Configuration shows the defaults as `dnm check` does.
@MainActor
@Suite struct ConfigurationDefaultsTests {
    @Test func theSummaryCarriesTheDefaultsOfTheCheckReport() throws {
        let rig = try AppRig()
        try rig.store.setLabelDefaults(LabelDefaults(textColor: .fixed(.custom(red: 1, green: 0.5, blue: 0)), size: .small))
        let summary = ConfigurationSummary.read(rig.labeler, configuration: AboutConfigurationTests.machine)
        let defaults = try #require(summary.defaults)
        #expect(defaults == rig.labeler.check(AboutConfigurationTests.machine).defaults)
        #expect(defaults.textColor == DefaultsInEffect.Entry(value: "#FF8000", source: .app))
        #expect(defaults.position == DefaultsInEffect.Entry(value: "bottom-left", source: .builtIn))
        #expect(DefaultRow.shown(defaults.position.value) == "Bottom left")
        #expect(DefaultRow.shown(defaults.textColor.value) == "#FF8000")
    }
}
