import DesktopNameApp
import DesktopNameCore
import DNMTestSupport
import Foundation
import Testing

/// The main window's label field (spec 014, T033, data-model.md QuickLabel, FR-013a).
@MainActor
@Suite struct QuickLabelTests {
    final class Recorder {
        var applied: [(LabelText, OptionRequest)] = []
    }

    func quick(label: Label?, recorder: Recorder) -> QuickLabel {
        let display = FakeWallpaperSystem.makeDisplay(name: "Built-in Display", uuid: "DISPLAY-A", isMain: true)
        return QuickLabel(display: display, currentLabel: label) { recorder.applied.append(($0, $1)) }
    }

    /// Spec 017: a new label leaves every option out, so the core gives it the shared defaults.
    @Test func aNewLabelLeavesEveryOptionOut() async throws {
        let recorder = Recorder()
        let quick = quick(label: nil, recorder: recorder)
        #expect(quick.text.isEmpty && !quick.canApply && quick.message == nil)
        quick.setText("Mail")
        await quick.apply()
        #expect(recorder.applied.map(\.1) == [OptionRequest()])
        #expect(quick.state == .closed)
    }

    @Test func aRelabelKeepsTheLabelsOptions() async throws {
        let recorder = Recorder()
        let label = Label(text: try LabelText("Mail"), look: .frosted, textColor: .light, position: .bottomRight, size: .large,
                          automatic: [.textColor])
        let quick = quick(label: label, recorder: recorder)
        #expect(quick.text == "Mail")
        #expect(!quick.canApply)   // unchanged
        quick.setText("Mail and calendar")
        await quick.apply()
        #expect(recorder.applied.first?.1 == OptionRequest(style: .fixed(.frosted), textColor: .automatic, position: .bottomRight, size: .large))
    }

    @Test func invalidTextKeepsLabelOffWithTheEditorsSentence() {
        let quick = quick(label: nil, recorder: Recorder())
        quick.setText("Quarterly planning and budget review")
        #expect(!quick.canApply)
        #expect(quick.message == "A label can have at most 30 characters; this one has 36.")
        quick.setText("Line\none")
        #expect(quick.text == "Lineone" && quick.canApply && quick.message == nil)
    }

    /// Spec 017 SC-001: with the same stored defaults, the main window and `dnm set` with nothing typed agree.
    @Test func theResultEqualsSetLabel() async throws {
        let app = try AppRig(), cli = try AppRig()
        let defaults = LabelDefaults(style: .fixed(.plain), position: .bottom)
        try app.store.setLabelDefaults(defaults)
        try cli.store.setLabelDefaults(defaults)
        let quick = QuickLabel(display: app.display, currentLabel: nil) { text, request in
            try app.controller.apply(text, request: request, on: app.display)
        }
        quick.setText("Mail")
        await quick.apply()
        try cli.labeler.setLabel(LabelText("Mail"), request: OptionRequest(), on: cli.display)
        #expect(try app.labeler.currentLabel(on: app.display) == cli.labeler.currentLabel(on: cli.display))
        #expect(try app.shownBytes() == cli.shownBytes())
    }
}
