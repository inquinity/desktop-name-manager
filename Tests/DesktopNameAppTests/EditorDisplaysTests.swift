import CoreGraphics
import DesktopNameApp
import DesktopNameCore
import DNMTestSupport
import Testing

/// What Style and Preview's header shows (spec 018 FR-006, FR-009, FR-011; data-model.md EditorDisplays).
@Suite struct EditorDisplaysTests {
    let main = FakeWallpaperSystem.makeDisplay(name: "Built-in Display", uuid: "A", isMain: true)
    let upper = FakeWallpaperSystem.makeDisplay(name: "Upper", uuid: "B", isMain: false)
    let lower = FakeWallpaperSystem.makeDisplay(name: "Lower", uuid: "C", isMain: false)

    func list(separate: Bool = true, aliases: [DisplayAlias] = []) -> EditorDisplays {
        // The main display on the right; two displays stacked on its left, sharing a left edge.
        EditorDisplays(displays: [(main, CGRect(x: 0, y: 0, width: 100, height: 100)),
                                  (lower, CGRect(x: -100, y: -100, width: 100, height: 100)),
                                  (upper, CGRect(x: -100, y: 0, width: 100, height: 100))],
                       aliases: aliases, separateSpaces: separate)
    }

    @Test func entriesRunLeftToRightTheHigherFirst() {
        #expect(list().entries.map(\.title) == ["Upper", "Lower", "Built-in Display"])
    }

    @Test func anAliasIsShownInsteadOfTheName() {
        let aliases = [DisplayAlias(name: "side", displayUUID: "B", displayName: "Upper"),
                       DisplayAlias(name: "left", displayUUID: "B", displayName: "Upper")]
        #expect(list(aliases: aliases).title(of: upper) == "left")   // the first in use, alphabetically
    }

    @Test func aMenuNeedsTwoDisplaysWithSeparateSpaces() {
        #expect(list().isMenu)
        #expect(!list(separate: false).isMenu)
        #expect(!EditorDisplays(displays: [(main, .zero)], aliases: [], separateSpaces: true).isMenu)
    }

    @Test func withOneDesktopAcrossDisplaysTheMainOneIsTheTarget() {
        #expect(list(separate: false).target(for: upper) == main)
        #expect(list().target(for: upper) == upper)
    }

    @Test func nextWrapsAndIsNilWithoutAMenu() {
        #expect(list().next(after: lower) == main)
        #expect(list().next(after: main) == upper)
        #expect(list(separate: false).next(after: main) == nil)
    }

    @Test func theFallbackIsTheWindowsDisplayElseTheMainOne() {
        let shown = EditorDisplays(displays: [(main, .zero), (upper, CGRect(x: -100, y: 0, width: 100, height: 100))],
                                   aliases: [], separateSpaces: true)
        #expect(!shown.contains(lower))
        #expect(shown.fallback(goneTitle: "Lower", windowDisplay: upper)?.display == upper)
        #expect(shown.fallback(goneTitle: "Lower", windowDisplay: lower)?.display == main)
        #expect(shown.fallback(goneTitle: "Lower", windowDisplay: nil)?.notice == "Lower was disconnected.")
    }
}
