# Contract: the `desktop-name-manager` cask

Rendered by `scripts/release.sh <version> cask` from `packaging/desktop-name-manager.rb.template` into
`Casks/desktop-name-manager.rb` in the tap. Required content:

| Stanza | Value | Why |
|---|---|---|
| `version` | the release version | FR-009 |
| `sha256` | the zip's SHA-256 | FR-009; Homebrew refuses a mismatch |
| `url` | `https://github.com/inquinity/desktop-name-manager/releases/download/v#{version}/desktop-name-manager-#{version}-arm64.zip` (from 0.4.0; `dnm-#{version}-arm64.zip` before) | FR-007, FR-009 |
| `name` | `Desktop Name Manager` | |
| `desc` | one line describing what it does | Homebrew audit |
| `homepage` | `https://github.com/inquinity/desktop-name-manager` | |
| `livecheck` | `url :url`, `strategy :github_latest` | FR-009 (detect new versions) |
| `depends_on macos:` | `:golden_gate` (macOS 27 or later; `:tahoe`, macOS 26, up to 0.4.0) | FR-009, FR-012 |
| `depends_on arch:` | `:arm64` | FR-009, FR-012 (Apple silicon only for 0.1.0) |
| `binary` | `"dnm"` and `"dnm", target: "desktop-name"` | both commands on the PATH (FR-009) |
| `zsh_completion`, `bash_completion` | `"completions/_dnm"`, `"completions/_desktop-name"`, and `"completions/dnm.bash", target: "dnm"` | shell completions from 0.1.2 (spec 007) |
| `caveats` | the Accessibility note (security plan S1) and where full removal is documented | FR-015 |

Must not contain:

- a `zap` stanza (stored data is never removed automatically, FR-015);
- any credential, personal path, user name or identifier (FR-019);
- anything that changes the tap's README (FR-010).

Acceptance: `brew audit --cask --strict --online` passes in a temporary local tap, and installing it there
gives working `dnm --version` and `desktop-name --version` with the same output, the three completion files in
Homebrew's `share/zsh/site-functions` and `etc/bash_completion.d`, and uninstalling removes them, before
anything is pushed (FR-011). The test installs and uninstalls the cask under its real name, so the `cask` stage
refuses to run while the cask is installed on that Mac.

## From 0.4.0 (amendment-app.md)

The zip holds `Desktop Name Manager.app` (with `dnm` in `Contents/Helpers/`), and the cask has `app "Desktop Name
Manager.app"`, `binary "#{appdir}/Desktop Name Manager.app/Contents/Helpers/dnm"` and the same with `target:
"desktop-name"`, besides the completion stanzas. Still no `zap`.

The release cask also has `conflicts_with cask: "desktop-name-manager@dev"` (from the dev track, below).

## The `desktop-name-manager@dev` cask

From [amendment-dev-track.md](../amendment-dev-track.md). Rendered from `packaging/desktop-name-manager@dev.rb.template`
into `Casks/desktop-name-manager@dev.rb` by a release's `cask` stage and by a dev build's (`--dev`). It is the release
cask with these differences:

| Stanza | Value | Why |
|---|---|---|
| `version` | `<version>,<build>` | a dev build and the release of the same version differ, so `brew upgrade` moves between them |
| `url` | after a release: `.../download/v#{version.csv.first}/desktop-name-manager-#{version.csv.first}-arm64.zip`; after a dev build: `.../download/dev-#{version.csv.first}-#{version.csv.second}/desktop-name-manager-#{version.csv.first}-#{version.csv.second}-arm64.zip` | both interpolate the version, as Homebrew's audit requires |
| `desc` | the release cask's, with "(dev builds)" | |
| `livecheck` | `skip` | no livecheck can produce `<version>,<build>`; the release stages write the cask |
| `conflicts_with` | `cask: "desktop-name-manager"` | both install the same app with the same bundle ID |

The tap lists it as `"any"` in `audit_exceptions/github_prerelease_allowlist.json`, because it points at a pre-release
or a full release in turn. Like the release cask it has no `zap` stanza.
