# Implementation Plan: Shared label defaults and a Defaults pane

**Branch**: `017-shared-defaults` | **Date**: 2026-12-12 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/017-shared-defaults/spec.md`

## Summary

The person's label defaults move from the app's preferences into the label store, so the app and `dnm` use the same
ones. Technically:
- a `defaults` field in the store's manifest and store format 4 (research R1, R2);
- one resolution rule in the core, applied under the store lock: typed, then the replaced label's own option, then the
  stored default, then the built-in default (R3);
- `automatic` accepted by `--style` and `--color` (R4), and lenient reading of the defaults (R5);
- the 0.5.x app preferences carried over once, never into a `DNM_STORE_DIR` store (R6);
- a Defaults pane after General built from the editor's controls, with a reset (R7);
- the defaults in `dnm check`, its JSON, and the Configuration pane (R8).

## Technical Context

**Language/Version**: Swift 6.4 (language mode 6), as the package.

**Primary Dependencies**: unchanged: Apple frameworks (AppKit, SwiftUI, CoreGraphics, ImageIO) and
swift-argument-parser for `dnm`. No new dependency.

**Storage**: the label store's manifest, format 3 → 4; new optional `defaults` object (data-model.md). A format 3
store is read as having no defaults and saved as format 4 at its first write. The app's preferences lose the four
`default*` keys after the one-time carry-over.

**Testing**: Swift Testing through `just test` (core unit tests, `dnm` contract tests, app-model tests, all on a
temporary store and the fake wallpaper system); live checks in quickstart.md.

**Target Platform**: macOS 27 or later, Apple silicon (unchanged).

**Project Type**: macOS menu-bar app and CLI sharing one core library (SwiftPM).

**Performance Goals**: none new; resolving four options is negligible next to rendering.

**Constraints**: with no defaults chosen, `dnm set` on an unlabeled Desktop behaves exactly as in 0.5.x (SC-003); a
throwaway store never sees the person's defaults (SC-006); no permission, no network, public APIs only.

**Development builds and the real store**: a development build keeps its data in its own folder (the data folder name
ends in `.dev`), so it never reads or converts the store the installed release uses; 0.5.0 keeps working beside it.
(Corrected 2026-12-12: an earlier version of this plan warned that a development build would convert the real store.)
The upgrade of a real 0.5.x store is therefore checked only at the 0.6.0 install (quickstart scenario 8).

**Scale/Scope**: about fifteen source files (core model, store, set and check operations; `dnm` set and check
commands; app settings, pane, model, quick label, editor wiring), their tests, the README, contracts of specs 001 and
014, `docs/app-and-cli.md` and the release notes.

**Minimum macOS**: 27, unchanged. Nothing newer than what 0.5.0 requires.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Check | Result |
|---|---|---|
| I. Public APIs only | A JSON field in the tool's own store and SwiftUI controls; no system interface | Pass |
| II. Never require SIP changes | Nothing touches SIP | Pass |
| III. Least permission | No permission involved | Pass |
| IV. Local-only | Defaults stay in the local store; no network or telemetry | Pass |
| V. Reversible changes | Defaults change no wallpaper; labels are removed and undone as before; reset returns to built-in | Pass |
| VI. Distributable via Homebrew | No packaging change | Pass |
| VII. Tested | Unit, contract and app tests (research R10); live checks listed in quickstart.md | Pass |
| VIII. Public-repo hygiene | Synthetic stores and values in tests and docs | Pass |

App Store goal: keeping the defaults in the store, not in preferences shared across processes, is what lets a
sandboxed app and `dnm` agree (spec 014 Clarifications). Pass.

Re-checked after Phase 1 design: unchanged, all pass. No complexity tracking needed.

## Project Structure

### Documentation (this feature)

```text
specs/017-shared-defaults/
├── spec.md
├── plan.md              # this file
├── research.md          # R1 to R10
├── data-model.md        # LabelDefaults, Choice, OptionRequest, manifest format 4
├── quickstart.md        # validation scenarios, live checks
├── contracts/
│   ├── cli.md           # set (resolution, automatic, help), check (text and JSON), store format (amends spec 001)
│   └── app-ui.md        # Defaults pane, General, Configuration, carry-over (amends spec 014)
├── checklists/
│   └── requirements.md
└── tasks.md             # T001 to T044
```

### Source Code (repository root)

```text
Sources/
├── DesktopNameCore/
│   ├── Model/Label.swift                  # Choice, OptionRequest, LabelDefaults (or a new Model/LabelDefaults.swift)
│   ├── Model/LabelOptionParsing.swift     # automatic for style and color; parse into OptionRequest
│   ├── Model/Stamp.swift                  # Manifest: defaults field, currentSchemaVersion = 4, lenient decode
│   ├── Operations/SetLabel.swift          # resolve OptionRequest under the lock; reuse key from resolved options
│   ├── Operations/LabelDefaults*.swift    # read, write, reset the defaults in a transaction
│   └── Operations/Check.swift             # "Label defaults" item; defaults object in the report
├── dnm/
│   ├── Commands/SetCommand.swift          # help text; automatic; build an OptionRequest
│   ├── Commands/CheckCommand.swift        # JSON defaults object
│   └── Completions.swift                  # automatic offered for --style and --color
├── DesktopNameApp/
│   ├── Main/MainWindowModel.swift         # SettingsPane.defaults after general; QuickLabel gets an empty request
│   ├── Model/AppSettings.swift            # four default* properties removed; carry-over source (R6)
│   ├── Model/LabelDefaultsModel.swift     # new: observable defaults backed by the store
│   ├── Model/QuickLabel.swift             # no options of its own on a new label; the core resolves
│   ├── Model/ConfigurationSummary.swift   # the defaults lines
│   └── Windows/SettingsWindowView.swift   # Defaults pane; General loses New Labels; Configuration shows defaults
└── DesktopNameManager/
    └── PopoverPresenter.swift             # editor opens on the store's defaults; carry-over at start

Tests/
├── DesktopNameCoreTests/  LabelDefaultsTests.swift (new), SetLabelTests, ReplaceLabelTests, ReuseKeyTests,
│                          StoreTests (format 4), LabelOptionsTests, AboutCheckTests
├── dnmTests/              SetOptionsContractTests, JsonContractTests, CompletionTests
└── DesktopNameAppTests/   SettingsTests, PaneTests, QuickLabelTests, EditorDraftTests, LabelDefaultsModelTests (new)

README.md, docs/app-and-cli.md, docs/release-notes/UNRELEASED.md
specs/001-labels-and-cli/spec.md and contracts/cli.md, specs/014-menu-bar-app/spec.md and contracts/app-ui.md,
contracts/app-settings.md, specs/016-nine-positions/spec.md (FR-012 annotation)
```

**Structure Decision**: the existing single-package layout. The rule lives in the core (R3) so `dnm` and the app
cannot drift; the app only presents and edits the stored defaults. The amended contracts of specs 001 and 014 are
edited in the same change; this spec's `contracts/` records the delta and points to them.

## Order of work

1. Core model: `Choice`, `OptionRequest`, `LabelDefaults` with encoding and lenient decoding; manifest field and format
   4; tests (format 3 read and upgraded, format 5 refused, unreadable entries).
2. Core resolution in `setLabel` (R3) and the defaults operations (read, write, reset); tests for the resolution table,
   relabel keeping options and automatic, reuse key. Existing callers pass an `OptionRequest` built from what they
   had, so behavior with no defaults is unchanged (SC-003) and every existing test still passes.
3. `dnm`: `automatic` for `--style` and `--color`, help text, completions; `check` item and JSON; contract tests.
4. App: `LabelDefaultsModel`, the Defaults pane, General without New Labels, Configuration lines, the editor and
   `QuickLabel` on the core rule, the one-time carry-over; tests.
5. Docs: README, contracts of specs 001 and 014 (and app-settings.md), the superseded answers in specs 001, 014 and
   016, `docs/app-and-cli.md`, release notes (the script change, FR-016; Known gaps updated, R9).
6. `just build`, `just test`, `just lint`, `just dead-code`; independent review; quickstart live checks.

## Complexity Tracking

None: the Constitution Check has no violations.
