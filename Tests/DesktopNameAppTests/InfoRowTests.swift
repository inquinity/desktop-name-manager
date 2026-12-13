@testable import DesktopNameApp
import Testing

/// The main window's form rows (spec 019 FR-001): no ellipsis for what would fit in the margin.
@MainActor @Suite struct InfoRowTests {
    @Test func aShortValueFits() {
        let fit = InfoRow.fit(value: "Mail", available: 200)
        #expect(fit.extend == 0 && !fit.cut)
    }

    @Test func aValueALittleTooLongRunsIntoTheMarginWhole() {
        let value = "desktop-name-manager-x"
        let fit = InfoRow.fit(value: value, available: InfoRow.measure(value) - 3)
        #expect(fit.extend == 3 && !fit.cut)
    }

    @Test func aLongerValueIsCut() {
        let fit = InfoRow.fit(value: String(repeating: "W", count: 30), available: 200)
        #expect(fit.extend == 0 && fit.cut)
    }
}
