import Foundation
import Testing
@testable import DesktopNameCore

@Suite struct ReplaceLabelTests {
    @Test func theReplacementIsRenderedFromTheOriginalNotThePreviousStamp() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        let original = try h.showOriginal()
        try h.labeler.setLabel(LabelText("Email"), on: h.display)
        let first = try #require(try h.manifest().stamps.first)

        // The Desktop now shows our stamp. Remove the stamp file: a replacement must still work,
        // which proves it does not read the previous stamp.
        h.store.removeFile(named: first.fileName)
        try h.labeler.setLabel(LabelText("Mail"), on: h.display)

        let stamps = try h.manifest().stamps
        let second = try #require(stamps.first { $0.id != first.id })
        #expect(URL(fileURLWithPath: second.original.path).resolvingSymlinksInPath() == original.resolvingSymlinksInPath())
        #expect(h.storeFiles == [second.fileName])
    }

    @Test func aMissingOriginalFailsAndChangesNothing() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        let original = try h.showOriginal()
        try h.labeler.setLabel(LabelText("Email"), on: h.display)
        let before = try h.manifest()
        let callsBefore = h.system.setCalls.count

        try FileManager.default.removeItem(at: original)
        do {
            try h.labeler.setLabel(LabelText("Mail"), on: h.display)
            Issue.record("expected an error")
        } catch let error as DnmError {
            if case .originalMissing = error {} else { Issue.record("wrong error: \(error)") }
        }
        #expect(try h.manifest() == before)
        #expect(h.system.setCalls.count == callsBefore)
    }

    @Test func aMovedOriginalIsFoundThroughItsBookmark() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        let original = try h.showOriginal()
        try h.labeler.setLabel(LabelText("Email"), on: h.display)

        let moved = h.root.appendingPathComponent("moved.png")
        try FileManager.default.moveItem(at: original, to: moved)
        try h.labeler.setLabel(LabelText("Mail"), on: h.display)

        #expect(try h.manifest().stamps.count == 2)
    }

    // MARK: Spec 017 FR-009: new text keeps the label's look

    private func labeled(_ h: LabelerHarness) throws {
        try h.showOriginal()
        try h.labeler.setLabel(LabelText("Email"), options: LabelOptions(look: .halo, textColor: .light, position: .top, size: .large),
                               on: h.display)
    }

    @Test func aRelabelWithNothingGivenKeepsAllFour() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        try labeled(h)
        let label = try h.labeler.setLabel(LabelText("Mail"), request: OptionRequest(), on: h.display).label
        #expect(label.look == .halo && label.textColor == .light && label.position == .top && label.size == .large)
    }

    @Test func aGivenOptionChangesOnlyItself() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        try labeled(h)
        let label = try h.labeler.setLabel(LabelText("Mail"), request: OptionRequest(position: .right), on: h.display).label
        #expect(label.look == .halo && label.textColor == .light && label.position == .right && label.size == .large)
    }

    @Test func anAutomaticStyleStaysAutomatic() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        try h.showOriginal()
        try h.labeler.setLabel(LabelText("Email"), options: LabelOptions(position: .center), on: h.display)
        let label = try h.labeler.setLabel(LabelText("Mail"), request: OptionRequest(), on: h.display).label
        #expect(label.automatic.isSuperset(of: [.look, .textColor]))
        #expect(label.position == .center)
    }

    @Test func storedDefaultsDoNotApplyToARelabel() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        try h.showOriginal()
        try h.labeler.setLabel(LabelText("Email"), on: h.display)   // built in: automatic, bottom-left, medium
        try h.store.setLabelDefaults(LabelDefaults(style: .fixed(.frosted), position: .center, size: .small))
        let label = try h.labeler.setLabel(LabelText("Mail"), on: h.display).label
        #expect(label.automatic.contains(.look))
        #expect(label.position == .bottomLeft && label.size == .medium)
    }
}

/// Spec 017: the built-in position and size, given or left out, make the same image, so they share a reuse key.
@Suite struct ReuseKeyBuiltInTests {
    @Test func theBuiltInPositionAndSizeKeyAsLeftOut() throws {
        let h = try LabelerHarness(); defer { h.cleanUp() }
        try h.showOriginal()
        try h.labeler.setLabel(LabelText("Mail"), on: h.display)
        let first = try #require(try h.manifest().stamps.first)
        try h.labeler.setLabel(LabelText("Mail"), options: LabelOptions(position: .bottomLeft, size: .medium), on: h.display)
        #expect(try h.manifest().stamps.count == 1)
        #expect(try h.manifest().stamps.first?.id == first.id)
    }
}
