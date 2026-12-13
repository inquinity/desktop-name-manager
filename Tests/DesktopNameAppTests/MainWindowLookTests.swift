import DesktopNameApp
import DesktopNameCore
import DNMTestSupport
import Foundation
import Testing

/// The main window's look line and the text it carries into Style and Preview (spec 019 FR-001, FR-003).
@MainActor
@Suite struct MainWindowLookTests {
    static let noActions = MainWindowActions(openEditor: {}, openSettings: { _ in }, quit: {}, close: {})

    func main(_ app: AppRig) -> MainWindowModel {
        MainWindowModel(display: app.display, controller: app.controller, settings: app.settings(), actions: Self.noActions)
    }

    @Test func anUnlabeledDesktopShowsTheBuiltInDefaults() throws {
        let app = try AppRig()
        #expect(main(app).lookLine == "Automatic style, automatic text color, bottom left, medium")
    }

    @Test func anUnlabeledDesktopShowsTheChosenDefaults() throws {
        let app = try AppRig()
        try app.store.setLabelDefaults(LabelDefaults(style: .fixed(.frosted), textColor: .fixed(.light), position: .top, size: .large))
        #expect(main(app).lookLine == "Frosted, light text, top, large")
    }

    @Test func aLabeledDesktopShowsItsOwnLook() throws {
        let app = try AppRig()
        try app.store.setLabelDefaults(LabelDefaults(style: .fixed(.frosted)))
        try app.labeler.setLabel(LabelText("Mail"),
                                 options: LabelOptions(look: .halo, textColor: .custom(red: 1, green: 0.5, blue: 0), position: .topRight, size: .small),
                                 on: app.display)
        #expect(main(app).lookLine == "Halo, #FF8000 text, top right, small")
    }

    @Test func theLineFollowsAChangeOfDefaults() throws {
        let app = try AppRig()
        let model = main(app)
        try app.store.setLabelDefaults(LabelDefaults(position: .center))
        model.storeChanged()
        #expect(model.lookLine.hasSuffix("center, medium"))
    }

    @Test func typedTextIsCarriedOnlyWhenItDiffers() throws {
        let app = try AppRig()
        try app.labeler.setLabel(LabelText("Mail"), on: app.display)
        let model = main(app)
        #expect(model.textForStyleAndPreview == nil)   // the label's own text
        model.quick.setText("Inbox")
        #expect(model.textForStyleAndPreview == "Inbox")
        model.quick.setText("   ")
        #expect(model.textForStyleAndPreview == nil)
    }
}
