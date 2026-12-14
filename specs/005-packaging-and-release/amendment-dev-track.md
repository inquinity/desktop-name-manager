# Amendment to spec 005: published dev builds and the `desktop-name-manager@dev` cask (after 0.6.0)

Decided 2026-12-13, after 0.6.0 was released: the next build of dnm, 0.6.1 or 0.7.0, goes to a dev track before it is
released. This amendment adopts the shared [Dev track](../../docs/RELEASING.md#dev-track) for dnm. The shared rules are
not repeated here; this file says what dnm does differently and what it decided. Contracts:
[release-procedure.md](contracts/release-procedure.md#published-dev-builds) and
[cask.md](contracts/cask.md#the-desktop-name-managerdev-cask).

## Decisions (2026-12-13)

- **Where it is specified:** this amendment to spec 005, like [amendment-app.md](amendment-app.md), since only the
  release procedure and the cask change.
- **No gate record for a dev build.** A dev build has not had a release's checks and says so in its notes. Its
  procedure log stays in `build.noindex/release-artifacts/dev-<v>-<n>/` and is never committed. Gate records remain a
  release requirement.
- **`@dev` is added before the first dev build**, pointing at the 0.6.0 release (`0.6.0,109`), so a Mac can switch to
  the dev track at once.
- **This Mac stays on the release track** until the first dev build is published; switching is a separate decision.

## What changes

| | Release | Published dev build (`--dev`) |
|---|---|---|
| Tag | `v<v>` on the commit `Release <v> build <n>` | `dev-<v>-<n>` on any commit; no commit is made |
| Stamp | `scripts/build-stamp.sh --release`: `<v> build <n>` | `scripts/build-stamp.sh --dev-build <n>`: `<v> build <n> · <commit>` |
| App bundle | release bundle ID; `CFBundleVersion` from the release commit | release bundle ID (the same app as the release, so its settings carry across a switch of track); `CFBundleVersion` is the number stamped from the tag |
| Zip | `desktop-name-manager-<v>-arm64.zip` | `desktop-name-manager-<v>-<n>-arm64.zip` |
| `check` | as before | no release commit, no gate record or maintainer gates; `UNRELEASED.md` must compose; tests, lint and the dead-code scan as before |
| `push` | `main` and the tag | the tag alone |
| GitHub | full release, Latest | pre-release, never Latest; notes from `UNRELEASED.md` (`packaging/dev-build-notes.md.template`) |
| `cask` | writes `desktop-name-manager` **and** moves `@dev` to the release (never to a lower build number) | writes `@dev` only |
| `reinstall` | puts back whichever cask the cask stage removed | the same; it never switches this Mac's track |
| `record` | appends the log, starts the next revision | refused |

Both casks are rendered from templates (`packaging/desktop-name-manager.rb.template`,
`packaging/desktop-name-manager@dev.rb.template`) and name each other in `conflicts_with`. The cask stage now audits in
a temporary tap that holds every cask of the tap and its `audit_exceptions/`, and takes the SHA-256 from the zip
downloaded back from the published release, compared with the one recorded at build time.

## Requirements

- **D-1.** A dev build's `dnm --version`, the app's About box and its `CFBundleVersion` all carry the tag's build number;
  `--version` also shows the commit.
- **D-2.** A dev build is signed, notarized, stapled and verified exactly like a release.
- **D-3.** A dev build never moves `main`, never changes `Version.xcconfig` or the notes, and never writes the release cask.
- **D-4.** `@dev` never moves to a lower build number; a release moves it only when the release's number is higher.
- **D-5.** Nothing is published, pushed or changed in the tap without `--go`; pushing the tap stays a separate approval.

## Tasks

- [x] D1. `scripts/build-stamp.sh --dev-build <n>`, with tests (`Tests/scripts/build-stamp-test.sh`).
- [x] D2. `scripts/make-app.sh release` takes a dev build's stamped number, with a test (`Tests/scripts/make-app-test.sh`).
- [x] D3. `just release --dev`; `just publish <stage> --dev`.
- [x] D4. `scripts/release.sh --dev` for every stage; the two-cask `cask` stage; `reinstall` puts back the removed cask.
- [x] D5. The `@dev` cask template, `conflicts_with` in the release cask, the dev-build notes template.
- [x] D6. Contracts, README ("Dev builds"), `CLAUDE.md`, release notes.
- [x] D7. The tap: `Casks/desktop-name-manager@dev.rb` at `0.6.0,109`, `conflicts_with` in the release cask, the
  allowlist entry `"any"`, the README row (pushed with the maintainer's approval).
- [x] D8. The shared `docs/RELEASING.md` (Status, Project differences) changed in homebrew-tap and synced here.
- [x] D9. The first dev build, with the maintainer's approval: `dev-0.6.1-110`, published 2026-12-13 as a pre-release; `@dev` at `0.6.1,110`, the release cask still at 0.6.0. Its cask stage found that the install test needed the other casks removed from the temporary tap (fixed in the same run).

Risk: medium for the scripts and templates; each publish is high and has its own approval. Rollback: revert the commits;
a published dev build is removed by deleting its pre-release and its `dev-*` tag; the tap commit is reverted on its own.
