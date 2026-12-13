@testable import DesktopNameApp
import Testing

@Suite struct AppInfoTests {
    @Test func theNameAndTheMenuBarText() {
        #expect(AppInfo.displayName == "Desktop Name Manager")
        #expect(AppInfo.menuBarText == "dnm")
    }
}

/// About's version line follows docs/RELEASING.md: "a.b.c build d", never "a.b.c (d)"; a development build shows its commit.
@Suite struct AppVersionTests {
    @Test func theStampWins() {
        #expect(AppVersion.text(stamped: "0.6.0 build 105 · 9e8c889", bundleVersion: "0.6.0", bundleBuild: "68")
                == "Version 0.6.0 build 105 · 9e8c889")
        #expect(AppVersion.text(stamped: "0.6.0 build 70", bundleVersion: "0.6.0", bundleBuild: "70")
                == "Version 0.6.0 build 70")
    }

    @Test func withoutAStampTheBundleIsShownInTheSameForm() {
        let text = AppVersion.text(stamped: nil, bundleVersion: "0.6.0", bundleBuild: "70")
        #expect(text == "Version 0.6.0 build 70")
        #expect(!text.contains("("))
    }
}
