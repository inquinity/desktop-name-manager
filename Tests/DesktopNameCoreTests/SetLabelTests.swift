import Foundation
import ImageIO
import Testing
@testable import DesktopNameCore
import DNMTestSupport

@Suite struct SetLabelTests {
    @Test func labelsOnlyTheTargetDisplay() throws {
        let other = FakeWallpaperSystem.makeDisplay(name: "LG HDR 4K", uuid: "DISPLAY-B", isMain: false, width: 800, height: 500, scale: 1)
        let h = try LabelerHarness(extraDisplays: [other]); defer { h.cleanUp() }
        let originalA = try h.showOriginal(name: "a.png")
        let originalB = try SyntheticImages.write(SyntheticImages.dark(), to: h.root.appendingPathComponent("b.png"))
        h.system.show(originalB, on: other)

        try h.labeler.setLabel(LabelText("Email"), on: h.display)

        #expect(h.system.setCalls.count == 1)
        #expect(h.system.setCalls[0].displayUUID == "DISPLAY-A")
        #expect(try h.system.currentWallpaper(on: other).url == originalB)
        #expect(try SyntheticImages.pixelSize(of: originalA) == (800, 500))   // original untouched
    }

    @Test func writesAStampNamedLikeOurFilesAndSetsItScaledToFill() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        try h.showOriginal()
        let result = try h.labeler.setLabel(LabelText("Email"), on: h.display)

        let stamp = try #require(try h.manifest().stamps.first)
        #expect(Housekeeping.isOurFileName(stamp.fileName))
        #expect(stamp.fileName.hasSuffix(".dnm.jpg"))
        #expect(stamp.isActive)
        #expect(stamp.pixelWidth == 800 && stamp.pixelHeight == 500)
        #expect(try SyntheticImages.pixelSize(of: h.store.fileURL(named: stamp.fileName)) == (800, 500))
        #expect(h.system.setCalls.last?.url.lastPathComponent == stamp.fileName)
        #expect(h.system.setCalls.last?.placement.scaling == 3)   // scale proportionally up or down (fill)
        #expect(result.label.text.value == "Email")
        #expect(!result.replaced)
        #expect(result.displayName == "Built-in Display")
    }

    @Test func recordsTheOriginalOnTheFirstLabel() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        let placement = WallpaperPlacement(scaling: 2, clipping: false, fillColor: Data([1, 2, 3]))
        let url = try h.showOriginal(placement: placement)
        try h.labeler.setLabel(LabelText("Email"), on: h.display)

        let original = try #require(try h.manifest().stamps.first).original
        #expect(URL(fileURLWithPath: original.path).resolvingSymlinksInPath() == url.resolvingSymlinksInPath())
        #expect(original.scaling == 2 && original.clipping == false && original.fillColor == Data([1, 2, 3]))
        #expect(original.bookmark != nil)
    }

    @Test func replacementKeepsTheOriginalAndRetiresTheOldStamp() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        try h.showOriginal()
        try h.labeler.setLabel(LabelText("Email"), on: h.display)
        let first = try #require(try h.manifest().stamps.first)

        let result = try h.labeler.setLabel(LabelText("Mail"), on: h.display)
        #expect(result.replaced)

        let stamps = try h.manifest().stamps
        #expect(stamps.count == 2)
        let old = try #require(stamps.first { $0.id == first.id }), new = try #require(stamps.first { $0.id != first.id })
        #expect(new.original == first.original)
        #expect(new.isActive)
        if case .retired(_, let reason) = old.state { #expect(reason == .replaced) } else { Issue.record("old stamp should be retired") }
        #expect(old.supersededBy == new.id)
        #expect(h.storeFiles.count == 2)   // the old stamp stays until `cleanup`
    }

    /// Spec 017 FR-009 (superseding spec 001's answer): a relabel keeps the old label's options for what is left out.
    @Test func replacementKeepsTheOldLabelsOptions() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        try h.showOriginal()
        try h.labeler.setLabel(LabelText("Email"), options: LabelOptions(look: .halo, textColor: .dark, position: .topRight, size: .large), on: h.display)
        let result = try h.labeler.setLabel(LabelText("Mail"), on: h.display)

        #expect(result.label.look == .halo && result.label.textColor == .dark)
        #expect(result.label.position == .topRight && result.label.size == .large)
        #expect(result.label.automatic.isEmpty)
    }

    /// Spec 016 FR-008, FR-011, SC-005: a label at a new position is stored, confirmed and removed like any other.
    @Test(arguments: [Position.left, .center, .right])
    func aMiddleRowLabelIsStoredConfirmedAndRemoved(_ position: Position) throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        let placement = WallpaperPlacement(scaling: 2, clipping: false, fillColor: Data([9, 8, 7]))
        let original = try h.showOriginal(placement: placement)
        let result = try h.labeler.setLabel(LabelText("Mail"), options: LabelOptions(position: position), on: h.display)
        #expect(result.label.position == position)
        #expect(result.confirmation.contains(", \(position.rawValue), "))
        #expect(try h.manifest().stamps.first?.label.position == position)

        guard case .removed = try h.labeler.removeLabel(on: h.display).outcome else { Issue.record("expected removal"); return }
        let restored = try h.system.currentWallpaper(on: h.display)
        #expect(restored.url?.resolvingSymlinksInPath() == original.resolvingSymlinksInPath())
        #expect(restored.placement == placement)
    }

    @Test func everyNewImageHasANewRandomFileName() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        try h.showOriginal()
        try h.labeler.setLabel(LabelText("One"), on: h.display)
        try h.labeler.setLabel(LabelText("Two"), on: h.display)
        let names = try h.manifest().stamps.map(\.fileName)
        #expect(Set(names).count == 2)
    }

    @Test func changeRecordPointsAtWhatTheSetProduced() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        try h.showOriginal()
        try h.labeler.setLabel(LabelText("Email"), on: h.display)
        let manifest = try h.manifest()
        let record = try #require(manifest.changes.first)
        #expect(record.kind == .set)
        #expect(record.displayUUID == "DISPLAY-A")
        #expect(record.produced == .stamp(id: manifest.stamps[0].id))
        #expect(record.before == .original(manifest.stamps[0].original))
        try h.labeler.setLabel(LabelText("Mail"), on: h.display)
        #expect(try h.manifest().changes.count == 1)   // one record per display
        #expect(try h.manifest().changes[0].kind == .replace)
    }

    @Test func aFileMadeByThisToolButUnknownToTheStoreIsNeverUsedAsAnOriginal() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        // A stamp from another store (another build, or a lost manifest) is showing on the Desktop.
        let stray = try SyntheticImages.write(SyntheticImages.dark(), to: h.root.appendingPathComponent("\(UUID().uuidString).dnm.png"))
        h.system.show(stray, on: h.display)
        do {
            try h.labeler.setLabel(LabelText("Email"), on: h.display)
            Issue.record("expected an error")
        } catch let error as DnmError {
            #expect(error.exitCode == 1)
            #expect((error.errorDescription ?? "").contains("not in this store"))
        }
        #expect(h.system.setCalls.isEmpty)
        #expect(try h.manifest().stamps.isEmpty)
    }

    @Test func theConfirmationLineNamesTheSize() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        try h.showOriginal()
        let large = try h.labeler.setLabel(LabelText("Mail"), options: LabelOptions(look: .halo, textColor: .light, size: .large), on: h.display)
        #expect(large.confirmation == "Labeled \"Mail\" on Built-in Display (halo, light text, bottom-left, large).")
        let medium = try h.labeler.setLabel(LabelText("Mail"), options: LabelOptions(look: .halo, textColor: .light, size: .medium), on: h.display)
        #expect(medium.confirmation.hasSuffix("bottom-left, medium)."))
    }
}

/// Spec 017: `setLabel` takes what is left out from the store's defaults (data-model.md Resolution).
@Suite("Options from the defaults") struct SetLabelDefaultsTests {
    @Test func withoutDefaultsANewLabelIsBuiltInAsBefore() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        try h.showOriginal()
        let label = try h.labeler.setLabel(LabelText("Mail"), request: OptionRequest(), on: h.display).label
        #expect(label.position == .bottomLeft && label.size == .medium)
        #expect(label.automatic == [.look, .textColor])
    }

    @Test func storedDefaultsFillWhatIsLeftOut() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        try h.showOriginal()
        try h.store.setLabelDefaults(LabelDefaults(style: .fixed(.frosted), textColor: .fixed(.light), position: .center, size: .large))
        let label = try h.labeler.setLabel(LabelText("Mail"), on: h.display).label
        #expect(label.look == .frosted && label.textColor == .light && label.position == .center && label.size == .large)
        #expect(label.automatic.isEmpty)
    }

    @Test func aGivenOptionWinsOverTheDefault() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        try h.showOriginal()
        try h.store.setLabelDefaults(LabelDefaults(style: .fixed(.frosted), position: .center, size: .large))
        let small = try h.labeler.setLabel(LabelText("Mail"), options: LabelOptions(size: .small), on: h.display).label
        #expect(small.size == .small && small.look == .frosted && small.position == .center)
        let automatic = try h.labeler.setLabel(LabelText("Inbox"), request: OptionRequest(style: .automatic), on: h.display).label
        #expect(automatic.automatic.contains(.look))
    }

    @Test func aDefaultReachesTheSameImageAsTheSameOptionsGiven() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        try h.showOriginal()
        try h.store.setLabelDefaults(LabelDefaults(style: .fixed(.halo), textColor: .fixed(.dark), position: .top, size: .large))
        try h.labeler.setLabel(LabelText("Mail"), on: h.display)
        let fromDefaults = try #require(try h.manifest().stamps.last)
        try h.labeler.removeLabel(on: h.display)
        try h.store.resetLabelDefaults()
        try h.labeler.setLabel(LabelText("Mail"), options: LabelOptions(look: .halo, textColor: .dark, position: .top, size: .large), on: h.display)
        let given = try #require(try h.manifest().stamps.last)
        #expect(given.id == fromDefaults.id)   // reused: the same reuse key
    }

    @Test func resetStoresAnEmptyRecordAndChangesNoLabel() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        try h.showOriginal()
        #expect(try !h.store.hasEverSetLabelDefaults())
        try h.store.setLabelDefaults(LabelDefaults(size: .large))
        try h.labeler.setLabel(LabelText("Mail"), on: h.display)
        try h.store.resetLabelDefaults()
        #expect(try h.store.hasEverSetLabelDefaults())
        #expect(try h.store.labelDefaults().isEmpty)
        #expect(try h.manifest().stamps.last?.label.size == .large)
    }
}

/// Spec 017 US2 scenario 7: every display labeled in one command takes the same defaults.
@Suite struct SetLabelDefaultsOnSeveralDisplaysTests {
    @Test func eachDisplayTakesTheSameDefaults() throws {
        let other = FakeWallpaperSystem.makeDisplay(name: "LG HDR 4K", uuid: "DISPLAY-B", isMain: false, width: 800, height: 500, scale: 1)
        let h = try LabelerHarness(extraDisplays: [other]); defer { h.cleanUp() }
        try h.showOriginal()
        let second = try SyntheticImages.write(SyntheticImages.dark(), to: h.root.appendingPathComponent("b.png"))
        h.system.show(second, on: other)
        try h.store.setLabelDefaults(LabelDefaults(style: .fixed(.halo), position: .top, size: .large))

        // `dnm set` calls `setLabel` once per display (DisplayBatch); each call reads the same stored defaults.
        let labels = try [h.display, other].map { try h.labeler.setLabel(LabelText("Mail"), request: OptionRequest(), on: $0).label }
        #expect(labels.count == 2)
        #expect(labels.allSatisfy { $0.look == .halo && $0.position == .top && $0.size == .large })
    }
}
