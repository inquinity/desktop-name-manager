import Foundation
import Testing

/// contracts/cli.md: option values, validation, and exit codes. Every case here fails during
/// validation, before the tool touches any wallpaper.
@Suite struct SetOptionsContractTests {
    @Test(.enabled(if: CLI.binary != nil), arguments: [
        ["set", ""],
        ["set", "   "],
        ["set", "Mail\nBox"],
        ["set", String(repeating: "a", count: 31)],
        ["set", "x", "--style", "neon"],
        ["set", "x", "--color", "red"],
        ["set", "x", "--color", "#12345"],
        ["set", "x", "--position", "middle"],
        ["set", "x", "--size", "huge"],
        ["set", "x", "--display", "no-such-display-anywhere"],
        ["set", "x", "--display", "1"],
        ["set"],
        ["set", "x", "--bogus"],
        ["frobnicate"],
        ["set", "x", "--desktop", "0"],
        ["set", "x", "--desktop", "two"],
        ["remove", "--desktop", "0"],
        ["undo", "--desktop", "0"],
        ["show", "--desktop", "0"],
        // The display is checked before any switching, so a bad name fails without the permission.
        ["set", "x", "--display", "no-such-display-anywhere", "--desktop", "2"],
    ])
    func invalidInputExitsTwoWithAMessageOnStandardError(_ arguments: [String]) throws {
        let result = try CLI.run(arguments)
        #expect(result.status == 2, "\(arguments): exit \(result.status), stderr: \(result.errors)")
        #expect(result.output.isEmpty)
        #expect(!result.errors.isEmpty)
    }

    @Test(.enabled(if: CLI.binary != nil))
    func theErrorNamesTheAcceptedValues() throws {
        let style = try CLI.run(["set", "x", "--style", "neon"])
        #expect(style.errors.contains("automatic, plain, halo, frosted"))
        let position = try CLI.run(["set", "x", "--position", "middle"])   // spec 016 Q2: still not a position
        #expect(position.status == 2)
        #expect(position.errors.contains("top-left, top, top-right, left, center, right, bottom-left, bottom, bottom-right"))
        let color = try CLI.run(["set", "x", "--color", "red"])
        #expect(color.errors.contains("automatic, light, dark, or #RRGGBB"))
    }

    /// Spec 016 FR-007 and spec 017 FR-011: `dnm set --help` lists the nine positions, `automatic`, and how an option
    /// left out is chosen.
    @Test(.enabled(if: CLI.binary != nil))
    func setHelpSaysHowOptionsLeftOutAreChosen() throws {
        let help = try CLI.run(["set", "--help"]).output.replacingOccurrences(of: "\n", with: " ")
            .split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
        #expect(help.contains("top-left, top, top-right, left, center, right, bottom-left, bottom or bottom-right. Left out: as --style; built in: bottom-left."))
        #expect(help.contains("automatic, plain, halo or frosted. Left out: the Desktop's current style, else the default chosen in the app, else automatic."))
        #expect(help.contains("automatic, light, dark or #RRGGBB. Left out: as --style; built in: automatic."))
        #expect(help.contains("small, medium or large. Left out: as --style; built in: medium."))
        #expect(help.contains("A script that must place a label the same way on every Mac names every option."))
    }

    @Test(.enabled(if: CLI.binary != nil))
    func helpAndVersionExitZeroOnStandardOutput() throws {
        let help = try CLI.run(["set", "--help"])
        #expect(help.status == 0)
        for option in ["--display", "--style", "--color", "--position", "--size"] { #expect(help.output.contains(option)) }
        let version = try CLI.run(["--version"])
        #expect(version.status == 0)
        #expect(!version.output.isEmpty)
    }

    @Test(.enabled(if: CLI.binary != nil))
    func desktopZeroSaysWhatItTakes() throws {
        let result = try CLI.run(["set", "x", "--desktop", "0"])
        #expect(result.errors.contains("--desktop takes a Desktop number, 1 or more."))
    }

    @Test(.enabled(if: CLI.binary != nil), arguments: ["set", "remove", "undo", "show"])
    func desktopIsOfferedWhereADesktopIsTargeted(_ command: String) throws {
        let help = try CLI.run([command, "--help"])
        #expect(help.output.contains("--desktop <n>"))
        #expect(help.output.contains("Accessibility"))
    }

    @Test(.enabled(if: CLI.binary != nil))
    func setHelpMentionsTheFullScreenEdgeCase() throws {
        #expect(try CLI.run(["set", "--help"]).output.contains("full-screen"))
    }

    @Test(.enabled(if: CLI.binary != nil))
    func aboutStatesThePermissions() throws {
        let about = try CLI.run(["about"])
        #expect(about.status == 0)
        #expect(about.output.contains("Accessibility is used only by --desktop and cleanup --scan"))
        #expect(about.output.contains("Acknowledgements:"))
        #expect(about.output.contains("swift-argument-parser 1.8.2 - Apache License 2.0 with Runtime Library Exception"))
        #expect(about.output.contains("Full license texts are in Licenses/."))
        // about has no JSON form (maintainer decision 2026-10-07).
        #expect(try CLI.run(["about", "--json"]).status == 2)
    }

    @Test(.enabled(if: CLI.binary != nil))
    func checkReportsAndChangesNothing() throws {
        let store = CLI.scratchStore()
        let check = try CLI.run(["check"], store: store)
        #expect(check.status == 0)
        #expect(check.output.contains("Space shortcuts"))
        let json = try CLI.run(["check", "--json"], store: store)
        let root = try #require(try JSONSerialization.jsonObject(with: Data(json.output.utf8)) as? [String: Any])
        #expect((root["items"] as? [[String: Any]])?.count == 8)
        // Spec 017 FR-014: the defaults in effect, each with its source.
        let defaults = try #require(root["defaults"] as? [String: [String: String]])
        #expect(defaults["style"] == ["value": "automatic", "source": "built-in"])
        #expect(defaults["textColor"] == ["value": "automatic", "source": "built-in"])
        #expect(defaults["position"] == ["value": "bottom-left", "source": "built-in"])
        #expect(defaults["size"] == ["value": "medium", "source": "built-in"])
        #expect(!FileManager.default.fileExists(atPath: store))
    }

    /// Spec 017 FR-014: a default chosen in the app is reported with `source` `app`, in text and JSON.
    @Test(.enabled(if: CLI.binary != nil))
    func checkShowsADefaultChosenInTheApp() throws {
        let store = CLI.scratchStore()
        defer { try? FileManager.default.removeItem(atPath: store) }
        try FileManager.default.createDirectory(atPath: store, withIntermediateDirectories: true)
        try Data(#"{"schemaVersion": 4, "stamps": [], "changes": [], "defaults": {"style": "halo", "position": "center"}}"#.utf8)
            .write(to: URL(fileURLWithPath: store).appendingPathComponent("manifest.json"))
        let text = try CLI.run(["check"], store: store).output
        #expect(text.contains("halo (chosen in the app), automatic text color (built in), center (chosen in the app), medium (built in)"))
        let json = try CLI.run(["check", "--json"], store: store)
        let root = try #require(try JSONSerialization.jsonObject(with: Data(json.output.utf8)) as? [String: Any])
        let defaults = try #require(root["defaults"] as? [String: [String: String]])
        #expect(defaults["style"] == ["value": "halo", "source": "app"])
        #expect(defaults["size"] == ["value": "medium", "source": "built-in"])
    }

    @Test(.enabled(if: CLI.binary != nil))
    func rootHelpDocumentsTheExitCodes() throws {
        let help = try CLI.run(["--help"])
        #expect(help.output.contains("Exit codes"))
        #expect(help.output.contains("unsupported wallpaper"))
    }
}

/// A build says which commit it came from, so a tester knows what they are running.
@Suite struct VersionStampTests {
    static func headCommit() -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["git", "rev-parse", "--short", "HEAD"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()
        guard (try? process.run()) != nil else { return nil }
        let text = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        let commit = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return commit.isEmpty ? nil : commit
    }

    @Test(.enabled(if: CLI.binary != nil))
    func versionIsPlainOrNamesTheCommit() throws {
        let output = try CLI.run(["--version"]).output.trimmingCharacters(in: .whitespacesAndNewlines)
        // "0.2.2 build 6" (release), "0.2.2 build 7 · <commit>[+]" (any other build), or the unstamped notice.
        #expect(output.range(of: #"^(\d+\.\d+\.\d+ build \d+( · [0-9a-f]+\+?)?|unknown version \(built without a build stamp\))$"#,
                             options: .regularExpression) != nil, "got: \(output)")
        // Built through `just`, the stamp names the commit that was checked out when it was built.
        if let range = output.range(of: #" · [0-9a-f]+"#, options: .regularExpression), let head = Self.headCommit() {
            let stamped = String(output[range].dropFirst(3))
            #expect(head.hasPrefix(stamped) || stamped.hasPrefix(head), "stamped \(stamped), HEAD \(head)")
        }
    }
}
