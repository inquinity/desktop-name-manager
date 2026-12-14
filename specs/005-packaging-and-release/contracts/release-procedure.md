# Contract: `scripts/release.sh`

```text
scripts/release.sh <version> <stage> [--dev] [--dry-run] [--go] [--tap DIR] [--uninstall-first] [--help]
just release                                  # before the stages: new build number, notes, "Release X build N", signed tag
just bump <major|minor|revision>              # raise the target above the latest release
just publish <stage> [--go] ...          # a stage for the version in Version.xcconfig
```

Run from the repository root on the maintainer's Mac. Stages run in the order `check`, `build`, `notarize`,
`verify`, `push`, `draft`, `publish`, `cask`, `reinstall`, `record`; each needs the previous
stage's output in `build.noindex/release-artifacts/<version>/`.

| Stage | Does | Publishes? |
|---|---|---|
| `check` | Gates: clean tree; `v<version>` is a signed tag on HEAD; the version equals `MARKETING_VERSION` in `Version.xcconfig` and has no GitHub release; HEAD's subject is "Release <version> build <n>"; `docs/release-notes/<version>.md` exists; `just test` and `just outskirts` pass; live-check records for macOS 26 and 27; `Acknowledgements.md` is up to date (the license check); the gate file's review line is confirmed. Names the first unmet gate. | no |
| `build` | (From 0.4.0, amendment-app.md: builds `dnm` and the app, assembles the bundle with `scripts/make-app.sh`, runs the binary checks on both executables, signs `Helpers/dnm` and then the app (hardened runtime, timestamp, no entitlements, verified with `--deep --strict`), and zips the payload folder as `desktop-name-manager-<version>-arm64.zip`. The text below is the 0.1 to 0.3 form.) Release build for arm64 with the release stamp; `dnm --version` equals `<version>`; binary checks (no build folder, home folder or user name in `strings`; only allowed libraries in `otool -L`); sign (hardened runtime, timestamp, no entitlements); verify the signature; generate the shell completion files from the binary (`completions/_dnm`, `completions/_desktop-name`, `completions/dnm.bash`; fail if one is missing, empty, unregistered or carries a build or home path; syntax-checked); zip `dnm`, `LICENSE`, `Acknowledgements.md`, `completions/` and the license files of the components in the binary (`Licenses/swift-argument-parser-LICENSE.txt`) with `ditto`; SHA-256. | no |
| `notarize` | Submit the zip, wait up to 30 minutes, require "Accepted"; on failure fetch Apple's log and stop. From 0.4.0: then staple the ticket to the app, validate it, and zip again (the checksum is of the stapled zip). | no (sends the zip to Apple) |
| `verify` | (From 0.4.0: the quarantined app must verify with `--deep --strict`, have a valid stapled ticket, and pass `spctl --assess` as Notarized Developer ID; `syspolicy_check` must report nothing; `Helpers/dnm --version` runs quarantined.) Unzip to a temporary folder, mark the binary as downloaded, run `dnm --version` (macOS's first-run check), `syspolicy_check distribution`, compare the SHA-256; results go to the procedure log. | no |
| `push` | Pushes `main` and the signed tag to `origin`. | **yes** (the code and tag). Needs `--go` |
| `draft` | `gh release create v<version> --draft --verify-tag` with the zip, the `.sha256` file and the rendered release notes. | a **draft**, not public. Needs `--go` |
| `publish` | Turns the draft public. | **yes**. Needs `--go` |
| `cask` | Renders the cask into the local tap clone given by `--tap`, runs `brew audit --cask --strict --online` and a local-tap install, run and uninstall test, then prints the `git` commands to commit and push the tap. Never pushes. | no (prints the push). Needs `--go` |
| `reinstall` | After `cask --uninstall-first` removed the cask from this Mac and the tap has been pushed: wait until the tap serves the version, install or upgrade only if the installed version differs, and check that `dnm --version` and `desktop-name --version` equal the release and every completion file is in place. | **yes**, with `--go` (installs software on this Mac) |
| `record` | Moves `Version.xcconfig` to the next revision (the build number stays), then appends the procedure log (kept in the build folder so the tree stays clean during the release) to the gate record; the maintainer reviews and commits both. Stages run after it name the next version. | no |

## Options

- `--dry-run`: runs `check` (reporting every unmet gate instead of stopping at the first) and `build`
  (always signing ad hoc), then prints what `notarize`, `verify`, `draft`,
  `publish` and `cask` would do. Sends nothing anywhere.
- `--go`: required by `push`, `draft`, `publish`, `cask` and `reinstall`; without it they print what they would do
  and exit 1.
- `--uninstall-first`: with `cask`, allows the stage to uninstall the cask installed on this Mac, after the audit has
  passed and only then, because the test installs the cask under its real name. Without it the stage refuses while the
  cask is installed. If the test then fails, the stage says how to get the published version back; after a success,
  push the tap and run `reinstall`.
- `--tap DIR`: the maintainer's local clone of `inquinity/homebrew-tap` (required by `cask`).

## Environment

Both are read by `scripts/local-secret` (see `docs/RELEASING.md`, Credentials), and have no default:

- `SIGNING_IDENTITY` in the environment, else in the git-ignored `Secrets.xcconfig`, else the keychain's
  only "Developer ID Application" identity (used by `build`; a dry run always signs ad hoc).
- `NOTARY_PROFILE` in the environment, else in `Secrets.xcconfig`: a `notarytool` keychain profile (used
  by `notarize`).

`Secrets.xcconfig.example` lists the names. Neither value is ever printed, logged or written to a file. A
missing or unusable one is reported by the setting's name only. The earlier `DNM_SIGNING_IDENTITY` and
`DNM_NOTARY_PROFILE` environment names are no longer read.

## Exit codes

`0` success; `1` a gate or step failed, or a stage needs `--go` (the message names it); `2` invalid
usage (unknown stage or option, malformed version).

## Output

Progress and results on standard output; errors on standard error. Nothing written outside
`build.noindex/release-artifacts/<version>/` (`dev-<version>-<n>/` for a dev build, and the
`cask-removed-for-test` note beside them), the gate record (releases only), a temporary folder (removed on exit) and,
for `cask`, the tap clone's `Casks/desktop-name-manager.rb` and `Casks/desktop-name-manager@dev.rb`.

## Published dev builds

From [amendment-dev-track.md](../amendment-dev-track.md) (after 0.6.0), following `docs/RELEASING.md`, "Dev track":

```text
just release --dev                            # the signed tag dev-<version>-<n> on HEAD (no commit), then check --dev
just publish <stage> --dev [--go] ...         # the same stages for that tag; record is refused
scripts/release.sh <version> <stage> --dev [--dry-run] [--go] [--tap DIR] [--uninstall-first]
```

`check`, `build` and `push` with `--dev` need exactly one tag `dev-<version>-<n>` on HEAD; `<n>` is the build number.
The later stages take that tag if HEAD has it, else the highest-numbered `dev-<version>-*` tag, and say so. The commit a
dev build shows is the tag's. Output goes to `build.noindex/release-artifacts/dev-<version>-<n>/`; there is no gate
record.

| Stage | With `--dev` |
|---|---|
| `check` | Clean tree, the signed dev tag on HEAD, the version in `Version.xcconfig`, `UNRELEASED.md` composes, no GitHub release for the tag, live checks recorded, `Acknowledgements.md` current, tests, lint, dead-code scan. No release-commit, gate-record or maintainer gates. |
| `build` | As for a release, stamped `--dev-build <n>`: `dnm --version` is `<version> build <n> · <commit>`; the app has the release bundle ID and `CFBundleVersion` `<n>`; the zip is `desktop-name-manager-<version>-<n>-arm64.zip`. |
| `notarize`, `verify` | As for a release. |
| `push` | The tag alone, never `main`. |
| `draft` | A draft pre-release, `--latest=false`, titled "Desktop Name Manager <version> build <n> (dev build)", notes from `packaging/dev-build-notes.md.template` and `UNRELEASED.md`. |
| `publish` | Public, still a pre-release; fails if GitHub does not report it as one. |
| `cask` | Writes only `Casks/desktop-name-manager@dev.rb` (version `<version>,<n>`, the dev-build url). Refuses if `@dev` holds a higher build. |
| `reinstall` | Puts back the cask the `cask` stage removed. If it removed none, it installs nothing (installing `@dev` would switch this Mac's track). |
| `record` | Refused. |

A release's `cask` stage writes both casks: `desktop-name-manager` at `<version>`, and `@dev` at `<version>,<n>` with
the release url, unless `@dev` holds a higher build number (then it is left and the stage says so).

For both kinds, the `cask` stage:

- takes the casks' SHA-256 from the zip downloaded back from the published release, and stops if it differs from the
  one recorded at build time;
- audits in a temporary tap holding every cask of the tap and its `audit_exceptions/`, and audits the casks it writes;
- install-tests the cask this build is published in;
- with `--uninstall-first`, removes whichever of the two casks is installed, and records it in
  `build.noindex/release-artifacts/cask-removed-for-test`; the record is kept when a later run finds nothing installed
  (a failed run left it, and `reinstall` still has to put that cask back);
- refuses to start while a temporary tap from an earlier run is left and dnm is installed, and says to delete the tap's
  folder rather than `brew untap --force`, which would uninstall dnm.

`reinstall` puts back the cask named in that record and never switches this Mac's track. If this build's `cask` stage
wrote that cask (the release cask, or `@dev`, which a release also writes), it waits until the tap serves the version
written and checks `dnm --version`, `desktop-name --version` and the app's version and build. Otherwise (the release
cask, after a dev build) it reinstalls it as the tap serves it.
