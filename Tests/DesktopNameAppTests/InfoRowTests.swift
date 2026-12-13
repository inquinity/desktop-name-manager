@testable import DesktopNameApp
import Testing

/// The main window's title-and-value rows (spec 019 FR-001): no ellipsis for what would fit in the spare gap.
@Suite struct InfoRowTests {
    let title = "Current label"

    @Test func aShortValueKeepsTheFullGap() {
        let layout = InfoRow.layout(title: title, value: "Mail", width: 292)
        #expect(layout.gap == InfoRow.gap && !layout.cut)
    }

    @Test func aValueThatFitsOnlyInTheSpareGapIsShownWhole() {
        let value = "desktop-name-manager-x"
        let width = InfoRow.measure(title) + InfoRow.measure(value) + InfoRow.tightGap + 2
        let layout = InfoRow.layout(title: title, value: value, width: width)
        #expect(layout.gap == InfoRow.tightGap && !layout.cut)
    }

    @Test func aLongerValueIsCutWithTheFullGap() {
        let layout = InfoRow.layout(title: title, value: String(repeating: "W", count: 30), width: 292)
        #expect(layout.gap == InfoRow.gap && layout.cut)
    }
}
