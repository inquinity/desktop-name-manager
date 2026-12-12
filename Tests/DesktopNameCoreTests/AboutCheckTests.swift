import Foundation
import Testing
@testable import DesktopNameCore
import DNMTestSupport

@Suite struct AboutTests {
    @Test func aboutStatesVersionDataAndPermissions() throws {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let info = About.info(dataDirectory: home.appendingPathComponent("Library/Application Support/x"), version: "1.2.3")
        #expect(info.version == "1.2.3")
        #expect(info.license == "MIT")
        #expect(info.dataDirectory == "~/Library/Application Support/x")
        #expect(info.permissions.contains { $0.contains("needs no permissions") })
        #expect(info.permissions.contains { $0.contains("Accessibility") && $0.contains("Move left a space") })
        #expect(info.permissions.contains { $0.contains("No network") && $0.contains("telemetry") })
        #expect(info.permissions.contains { $0.contains("every program run in that app") })
    }
}

@Suite struct CheckTests {
    static let ready = Configuration(macOSVersion: "Version 26.0 (Build 25A1)", chip: "Apple M1", displaysHaveSeparateSpaces: true, accessibilityGranted: true)

    func item(_ name: String, in report: CheckReport) throws -> CheckItem {
        try #require(report.items.first { $0.name == name })
    }

    @Test func aReadyMacHasNothingToFixExceptWhatCannotBeRead() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        let report = h.labeler.check(Self.ready)
        #expect(report.items.map(\.name) == ["macOS", "Separate Spaces", "Displays", "Aliases", "Label defaults", "Accessibility", "Space shortcuts", "Stored labels"])
        #expect(report.items.allSatisfy { $0.state != .attention })
        #expect(try item("Space shortcuts", in: report).state == .unknown)
        #expect(try item("Displays", in: report).detail == "Built-in Display (main)")
        #expect(try item("macOS", in: report).detail.contains("Apple M1"))
    }

    @Test func missingSettingsSayHowToFixThem() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        var configuration = Self.ready
        configuration.displaysHaveSeparateSpaces = false
        configuration.accessibilityGranted = false
        let report = h.labeler.check(configuration)
        let spaces = try item("Separate Spaces", in: report)
        #expect(spaces.state == .attention && spaces.fix?.contains("Displays have separate Spaces") == true)
        let access = try item("Accessibility", in: report)
        #expect(access.state == .attention && access.fix?.contains("Privacy & Security > Accessibility (macOS 26)") == true
            && access.fix?.contains("Device Control and Data Access (macOS 27)") == true)
        #expect(access.detail.contains("Only --desktop and cleanup --scan need it"))
        #expect(access.detail.contains("every program run in that app"))
    }

    @Test func storedLabelsCountWhatCleanupCouldFree() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        try h.showOriginal()
        try h.labeler.setLabel(LabelText("One"), on: h.display)
        try h.labeler.setLabel(LabelText("Two"), on: h.display)
        let fresh = try item("Stored labels", in: h.labeler.check(Self.ready)).detail
        #expect(fresh.hasPrefix("1 active label, 2 labeled images") && fresh.hasSuffix("Nothing to clean up."), "the older one can still be undone")
        h.clock.advance(minutes: 31 * 24 * 60)
        let later = try item("Stored labels", in: h.labeler.check(Self.ready)).detail
        #expect(later.hasPrefix("1 active label, 2 labeled images"))
        #expect(later.contains("`dnm cleanup` could free"))
    }

    @Test func checkChangesNothing() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        _ = h.labeler.check(Self.ready)
        #expect(!FileManager.default.fileExists(atPath: h.store.directory.path))
    }

    @Test func checkJSONHasAnExplicitNullFix() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        let json = try Reports.json(h.labeler.check(Self.ready))
        let root = try #require(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
        let first = try #require((root["items"] as? [[String: Any]])?.first)
        #expect(Set(first.keys) == ["name", "state", "detail", "fix"])
        #expect(first["fix"] is NSNull)
    }

    // MARK: Label defaults row (spec 017 FR-014)

    @Test func theDefaultsAreListedWithWhereEachComesFrom() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        let none = try item("Label defaults", in: h.labeler.check(Self.ready))
        #expect(none.state == .info)
        #expect(none.detail == "automatic style (built in), automatic text color (built in), bottom-left (built in), medium (built in)")

        try h.store.setLabelDefaults(LabelDefaults(style: .fixed(.frosted), position: .center, size: .large))
        let report = h.labeler.check(Self.ready)
        let row = try item("Label defaults", in: report)
        #expect(row.state == .info && row.fix == nil)
        #expect(row.detail == "frosted (chosen in the app), automatic text color (built in), center (chosen in the app), large (chosen in the app)")
        #expect(report.defaults?.style == DefaultsInEffect.Entry(value: "frosted", source: .app))
        #expect(report.defaults?.textColor == DefaultsInEffect.Entry(value: "automatic", source: .builtIn))
    }

    @Test func anUnreadableEntryNeedsAttentionAndSaysHowToFixIt() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        try FileManager.default.createDirectory(at: h.store.directory, withIntermediateDirectories: true)
        try Data(#"{"schemaVersion": 4, "stamps": [], "changes": [], "defaults": {"size": "huge", "position": "top"}}"#.utf8)
            .write(to: h.store.manifestURL)
        let row = try item("Label defaults", in: h.labeler.check(Self.ready))
        #expect(row.state == .attention)
        #expect(row.detail.hasPrefix("automatic style (built in), automatic text color (built in), top (chosen in the app), medium (built in)"))
        #expect(row.detail.hasSuffix("The size could not be read; the built-in one is used."))
        #expect(row.fix == "Choose it again in the app's Settings › Defaults.")
    }

    @Test func defaultsThatAreNotAnObjectAreReported() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        try FileManager.default.createDirectory(at: h.store.directory, withIntermediateDirectories: true)
        try Data(#"{"schemaVersion": 4, "stamps": [], "changes": [], "defaults": 7}"#.utf8).write(to: h.store.manifestURL)
        let row = try item("Label defaults", in: h.labeler.check(Self.ready))
        #expect(row.state == .attention)
        #expect(row.detail.hasSuffix("The stored defaults could not be read; the built-in ones are used."))
    }

    // MARK: Aliases row (spec 006)

    @Test func noAliasesIsInformation() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        let row = try item("Aliases", in: h.labeler.check(Self.ready))
        #expect(row.state == .info && row.detail == "None set.")
    }

    @Test func aliasesAreCountedAndAbsentOnesNoted() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        try h.labeler.setAlias("desk", display: nil)
        #expect(try item("Aliases", in: h.labeler.check(Self.ready)).detail == "1 alias.")
        try h.store.transaction { $0.aliases.append(DisplayAlias(name: "old", displayUUID: "GONE", displayName: "Studio Display")) }
        let row = try item("Aliases", in: h.labeler.check(Self.ready))
        #expect(row.state == .ok && row.detail == "2 aliases; 1 for a display not connected now.")
    }

    @Test func anOverriddenAliasNeedsAttentionAndSaysHowToFixIt() throws {
        let h = try LabelerHarness(extraDisplays: [FakeWallpaperSystem.makeDisplay(name: "DP1", uuid: "DISPLAY-B", isMain: false)])
        defer { h.cleanUp() }
        try h.store.transaction { $0.aliases.append(DisplayAlias(name: "dp1", displayUUID: "DISPLAY-A", displayName: "Built-in Display")) }
        let row = try item("Aliases", in: h.labeler.check(Self.ready))
        #expect(row.state == .attention)
        #expect(row.detail == "Alias dp1 is not used while a display named DP1 is connected.")
        #expect(row.fix?.contains("dnm alias --remove dp1") == true)
    }
}
