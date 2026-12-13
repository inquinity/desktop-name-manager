import CoreGraphics
import DesktopNameApp
import DesktopNameCore
import DNMTestSupport
import Foundation
import Testing

/// The Style and Preview window's model (spec 018, data-model.md), over the fake wallpaper system: two displays side
/// by side, each with its own wallpaper.
@MainActor
@Suite struct EditorSessionTests {
    @MainActor final class Rig {
        let app: AppRig
        let left = FakeWallpaperSystem.makeDisplay(name: "Built-in Display", uuid: "DISPLAY-A", isMain: true, width: 800, height: 500, scale: 1)
        let right = FakeWallpaperSystem.makeDisplay(name: "Studio Display", uuid: "DISPLAY-B", isMain: false, width: 800, height: 500, scale: 1)
        let otherWallpaper: URL
        var separateSpaces = true
        let session: EditorSession

        init() throws {
            app = try AppRig(displays: [left, right])
            otherWallpaper = try SyntheticImages.write(SyntheticImages.dark(), to: app.root.appendingPathComponent("dark.png"))
            app.system.show(otherWallpaper, on: right)
            var holder: Rig?
            session = EditorSession(controller: app.controller, labelDefaults: LabelDefaultsModel(store: app.store),
                                    readDisplays: { holder?.displays() ?? EditorDisplays(displays: [], aliases: [], separateSpaces: true) },
                                    previewWidth: 200, chipWidth: 60, savedNoticeSeconds: 0.05)
            holder = self
        }

        /// The right display sits to the right of the left one.
        func displays() -> EditorDisplays {
            let frames = [left.uuid: CGRect(x: 0, y: 0, width: 800, height: 500), right.uuid: CGRect(x: 800, y: 0, width: 800, height: 500)]
            let connected = app.system.connectedDisplays.map { ($0, frames[$0.uuid] ?? .zero) }
            return EditorDisplays(displays: connected, aliases: (try? app.labeler.aliases()) ?? [], separateSpaces: separateSpaces)
        }
    }

    func settle(_ draft: EditorDraft?) async throws {
        for _ in 0..<1_000 {
            try await Task.sleep(for: .milliseconds(10))
            if draft?.isRendering != true, draft?.state != .loading { return }
        }
        Issue.record("the draft did not settle within 10 s")
    }

    @Test func opensForTheDisplayAskedWithTheDefaults() async throws {
        let rig = try Rig()
        try rig.app.store.setLabelDefaults(LabelDefaults(style: .fixed(.halo), position: .top))
        await rig.session.open(for: rig.right).value
        let draft = try #require(rig.session.draft)
        #expect(draft.display.uuid == rig.right.uuid)
        #expect(draft.style == .halo && draft.position == .top)
        #expect(rig.session.displays.isMenu)
        #expect(rig.session.displays.entries.map(\.title) == ["Built-in Display", "Studio Display"])
    }

    @Test func choosingAnotherDisplayKeepsTheEditsAndApplyLabelsIt() async throws {
        let rig = try Rig()
        await rig.session.open(for: rig.left).value
        let draft = try #require(rig.session.draft)
        draft.setText("Mail")
        draft.setStyle(.frosted)
        draft.setPosition(.top)
        try await settle(draft)
        let leftPreview = draft.preview
        await rig.session.choose(rig.right)
        try await settle(draft)
        #expect(draft.display.uuid == rig.right.uuid)
        #expect(draft.text == "Mail" && draft.style == .frosted && draft.position == .top)
        #expect(draft.preview != nil && draft.preview !== leftPreview)
        await draft.apply()
        #expect(try rig.app.labeler.currentLabel(on: rig.right)?.text.value == "Mail")
        #expect(try rig.app.labeler.currentLabel(on: rig.left) == nil)
    }

    @Test func openingAgainChoosesTheDisplayAndKeepsTheEdits() async throws {
        let rig = try Rig()
        await rig.session.open(for: rig.left).value
        let draft = try #require(rig.session.draft)
        draft.setText("Mail")
        await rig.session.open(for: rig.right).value
        #expect(rig.session.draft === draft)
        #expect(draft.display.uuid == rig.right.uuid && draft.text == "Mail")
    }

    @Test func theHotkeyStepsToTheNextDisplayAndWraps() async throws {
        let rig = try Rig()
        await rig.session.open(for: rig.left).value
        await rig.session.chooseNext()
        #expect(rig.session.draft?.display.uuid == rig.right.uuid)
        await rig.session.chooseNext()
        #expect(rig.session.draft?.display.uuid == rig.left.uuid)
    }

    @Test func withOneDesktopAcrossDisplaysOnlyTheMainOneIsLabeled() async throws {
        let rig = try Rig()
        rig.separateSpaces = false
        await rig.session.open(for: rig.right).value
        #expect(rig.session.draft?.display.uuid == rig.left.uuid)
        #expect(!rig.session.displays.isMenu)
        await rig.session.chooseNext()
        #expect(rig.session.draft?.display.uuid == rig.left.uuid)
    }

    @Test func aDisconnectedDisplayFallsBackAndSaysSo() async throws {
        let rig = try Rig()
        await rig.session.open(for: rig.right).value
        let draft = try #require(rig.session.draft)
        draft.setText("Mail")
        rig.app.system.connectedDisplays = [rig.left]
        await rig.session.displaysChanged(windowDisplay: rig.right)   // the window was on the display that went away
        #expect(draft.display.uuid == rig.left.uuid && draft.text == "Mail")
        #expect(draft.notice == "Studio Display was disconnected.")
        draft.setSize(.large)
        #expect(draft.notice == nil)
    }

    @Test func browsingShowsEachDisplaysOwnLabel() async throws {
        let rig = try Rig()
        try rig.app.labeler.setLabel(LabelText("Inbox"), options: LabelOptions(look: .halo, size: .large), on: rig.right)
        await rig.session.open(for: rig.left).value
        let draft = try #require(rig.session.draft)
        let fresh = (text: draft.text, style: draft.style, size: draft.size)
        await rig.session.choose(rig.right)
        #expect(draft.text == "Inbox" && draft.style == .halo && draft.size == .large && draft.isUntouched)
        await rig.session.choose(rig.left)
        #expect(draft.text == fresh.text && draft.style == fresh.style && draft.size == fresh.size)
    }

    @Test func anEditOfAnOptionAloneIsKept() async throws {
        let rig = try Rig()
        try rig.app.labeler.setLabel(LabelText("Inbox"), on: rig.right)
        await rig.session.open(for: rig.left).value
        let draft = try #require(rig.session.draft)
        draft.setStyle(.halo)
        await rig.session.choose(rig.right)
        #expect(draft.text.isEmpty && draft.style == .halo && !draft.isUntouched)
    }

    @Test func typingAndDeletingIsBrowsingAgain() async throws {
        let rig = try Rig()
        try rig.app.labeler.setLabel(LabelText("Inbox"), on: rig.right)
        await rig.session.open(for: rig.left).value
        let draft = try #require(rig.session.draft)
        draft.setText("M")
        #expect(!draft.isUntouched)
        draft.setText("")
        #expect(draft.isUntouched)
        await rig.session.choose(rig.right)
        #expect(draft.text == "Inbox")
    }

    @Test func textFromTheMainWindowIsAnEditAndIsKept() async throws {
        let rig = try Rig()
        try rig.app.labeler.setLabel(LabelText("Inbox"), on: rig.right)
        await rig.session.open(for: rig.left, text: "Mail").value
        let draft = try #require(rig.session.draft)
        await rig.session.choose(rig.right)
        #expect(draft.text == "Mail" && draft.replaces == "Replaces \u{2018}Inbox\u{2019}.")
    }

    @Test func browsingFollowsAnotherDesktopOrALabelSetElsewhere() async throws {
        let rig = try Rig()
        await rig.session.open(for: rig.left).value
        let draft = try #require(rig.session.draft)
        try await settle(draft)
        try rig.app.labeler.setLabel(LabelText("Work"), options: LabelOptions(look: .halo), on: rig.left)
        await rig.session.refresh()
        #expect(draft.text == "Work" && draft.style == .halo && draft.isUntouched)
    }

    @Test func aSpaceSwitchShowsTheNewDesktopAndApplyLabelsIt() async throws {
        let rig = try Rig()
        await rig.session.open(for: rig.left).value
        let draft = try #require(rig.session.draft)
        draft.setText("Mail")
        try await settle(draft)
        let before = draft.preview
        // Another Desktop with another wallpaper is now on screen.
        rig.app.system.show(rig.otherWallpaper, on: rig.left)
        await rig.session.refresh()
        try await settle(draft)
        #expect(draft.text == "Mail" && draft.preview !== before)
        await draft.apply()
        #expect(try rig.app.labeler.currentLabel(on: rig.left)?.text.value == "Mail")
    }

    @Test func aRefreshWithNothingChangedKeepsThePicture() async throws {
        let rig = try Rig()
        await rig.session.open(for: rig.left).value
        let draft = try #require(rig.session.draft)
        try await settle(draft)
        let before = draft.preview
        await rig.session.refresh()
        #expect(draft.state != .loading && draft.preview === before)
    }

    @Test func theReplacesLineFollowsTheLabelOnTheChosenDisplay() async throws {
        let rig = try Rig()
        try rig.app.labeler.setLabel(LabelText("Inbox"), on: rig.right)
        await rig.session.open(for: rig.left).value
        let draft = try #require(rig.session.draft)
        #expect(draft.replaces == nil)
        await rig.session.choose(rig.right)
        #expect(draft.replaces == "Replaces \u{2018}Inbox\u{2019}.")
        _ = try rig.app.labeler.removeLabel(on: rig.right)
        await rig.session.refresh()
        #expect(draft.replaces == nil && !draft.canRemove)
    }

    @Test func anAliasNamesTheDisplay() async throws {
        let rig = try Rig()
        _ = try rig.app.labeler.setAlias("desk", on: rig.right)
        await rig.session.open(for: rig.left).value
        #expect(rig.session.displays.entries.map(\.title) == ["Built-in Display", "desk"])
    }

    @Test func useAsDefaultsSavesTheFourButNotTheText() async throws {
        let rig = try Rig()
        await rig.session.open(for: rig.left).value
        let draft = try #require(rig.session.draft)
        #expect(!rig.session.canUseAsDefaults)   // a fresh draft starts on the defaults
        draft.setText("Mail")
        draft.setStyle(.frosted)
        draft.setColor(.dark)
        draft.setPosition(.center)
        draft.setSize(.large)
        #expect(rig.session.canUseAsDefaults)
        rig.session.useAsDefaults()
        let stored = try rig.app.store.labelDefaults()
        #expect(stored.style == .fixed(.frosted) && stored.textColor == .fixed(.dark))
        #expect(stored.position == .center && stored.size == .large)
        #expect(rig.session.savedNotice == "Saved as defaults." && !rig.session.canUseAsDefaults)
        #expect(rig.session.labelDefaults.position == .center)   // a Defaults pane sharing the model shows it at once
        #expect(try rig.app.labeler.currentLabel(on: rig.left) == nil)
        for _ in 0..<500 where rig.session.savedNotice != nil { try await Task.sleep(for: .milliseconds(10)) }
        #expect(rig.session.savedNotice == nil)   // it goes after a moment
    }

    @Test func automaticIsSavedAsAutomatic() async throws {
        let rig = try Rig()
        try rig.app.store.setLabelDefaults(LabelDefaults(style: .fixed(.halo)))
        await rig.session.open(for: rig.left).value
        let draft = try #require(rig.session.draft)
        draft.setStyle(.automatic)
        rig.session.useAsDefaults()
        #expect(try rig.app.store.labelDefaults().style == .automatic)
    }

    @Test func textFromTheMainWindowStartsAFreshDraftButNotAnOpenOne() async throws {
        let rig = try Rig()
        await rig.session.open(for: rig.left, text: "Mail").value
        let draft = try #require(rig.session.draft)
        #expect(draft.text == "Mail" && draft.state == .ready)
        draft.setText("Inbox")
        await rig.session.open(for: rig.left, text: "Other").value
        #expect(draft.text == "Inbox")
    }

    @Test func switchingToAnUnsupportedDisplayShowsNoOtherPicture() async throws {
        let rig = try Rig()
        let dynamic = try SyntheticImages.writeMultiFrame(to: rig.app.root.appendingPathComponent("Dynamic.tiff"))
        rig.app.system.show(dynamic, on: rig.right)
        await rig.session.open(for: rig.left).value
        let draft = try #require(rig.session.draft)
        draft.setText("Mail")
        try await settle(draft)
        #expect(draft.preview != nil)
        await rig.session.choose(rig.right)
        try await settle(draft)
        #expect(draft.state == .unsupported && draft.message == "Dynamic wallpapers are not supported.")
        #expect(draft.preview == nil && draft.chips.isEmpty)   // not the left display's picture
        #expect(!draft.canApply && draft.text == "Mail")
    }

    @Test func aNewMainDisplayWithOneDesktopMovesWithoutANotice() async throws {
        let rig = try Rig()
        rig.separateSpaces = false
        await rig.session.open(for: rig.left).value
        // The menu bar moved to the other display: it is now the main one.
        var left = rig.left, right = rig.right
        left.isMain = false
        right.isMain = true
        rig.app.system.connectedDisplays = [left, right]
        await rig.session.displaysChanged(windowDisplay: left)
        let draft = try #require(rig.session.draft)
        #expect(draft.display.uuid == rig.right.uuid && draft.notice == nil)
    }

    @Test func aDisconnectWhileApplyingSaysNothingFalse() async throws {
        let rig = try Rig()
        await rig.session.open(for: rig.right).value
        let draft = try #require(rig.session.draft)
        draft.setText("Mail")
        let applying = Task { await draft.apply() }
        for _ in 0..<200 where draft.state != .applying { await Task.yield() }
        rig.app.system.connectedDisplays = [rig.left]
        await rig.session.displaysChanged(windowDisplay: rig.left)
        #expect(draft.notice == nil)
        await applying.value
    }

    @Test func aFailedUseAsDefaultsSaysWhyAndNotSaved() async throws {
        let rig = try Rig()
        await rig.session.open(for: rig.left).value
        let draft = try #require(rig.session.draft)
        draft.setSize(.large)
        // A store written by a newer version refuses the change.
        try FileManager.default.createDirectory(at: rig.app.store.directory, withIntermediateDirectories: true)
        try Data(#"{"schemaVersion": 99, "labels": []}"#.utf8).write(to: rig.app.store.manifestURL)
        rig.session.useAsDefaults()
        #expect(rig.session.savedNotice == nil)
        #expect(rig.session.defaultsFailure?.contains("newer") == true)
    }

    @Test func aCustomColorFromTheWellMatchesOnceSaved() async throws {
        let rig = try Rig()
        await rig.session.open(for: rig.left).value
        let draft = try #require(rig.session.draft)
        draft.setColor(.custom(red: 0.123456, green: 0.654321, blue: 0.999))   // finer than the store keeps
        rig.session.useAsDefaults()
        #expect(rig.session.savedNotice != nil && !rig.session.canUseAsDefaults)
    }

    @Test func closingDropsTheDraftWithNoChange() async throws {
        let rig = try Rig()
        await rig.session.open(for: rig.left).value
        rig.session.draft?.setText("Mail")
        rig.session.closed()
        #expect(rig.session.draft == nil && !rig.session.isOpen)
        #expect(rig.app.system.setCalls.isEmpty)
        await rig.session.open(for: rig.left).value
        #expect(rig.session.draft?.text == "")
    }
}
