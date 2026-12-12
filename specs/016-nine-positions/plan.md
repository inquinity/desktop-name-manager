# Implementation Plan: Nine label positions

**Branch**: `016-nine-positions` | **Date**: 2026-12-12 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/016-nine-positions/spec.md`

## Summary

Add a middle row to the label positions (`left`, `center`, `right`) so the grid has nine cells, in `dnm` and the app,
without moving the six existing positions. Technically: three new cases on the core's `Position`, its cases reordered
to grid order (which orders the error message, completions and Settings picker); one new branch in `Painter.layout`
placing the box halfway between the existing bottom and top rows (research R1); exhaustive alignment switches in the
painter and the editor's chips; a three-row `PositionGrid` built from `Position.allCases`; and the help text, docs,
contracts and release notes. No store change (Q3; the downgrade gap is a release note, research R5).

## Technical Context

**Language/Version**: Swift 6.4 (language mode 6), as the package.

**Primary Dependencies**: unchanged: Apple frameworks (AppKit, SwiftUI, CoreGraphics, ImageIO) and
swift-argument-parser for `dnm`. No new dependency.

**Storage**: the existing label store, format 3, unchanged. New positions are stored by their raw values
(`left`, `center`, `right`) in the same field.

**Testing**: Swift Testing through `just test` (unit, contract, app-model tests with the fake wallpaper system and a
temporary store); local-only snapshot and legibility runs over `wallpaper-samples/` (`just test --filter
LegibilitySweep`); one live check (quickstart).

**Target Platform**: macOS 27 or later, Apple silicon (unchanged since 0.5.0).

**Project Type**: macOS menu-bar app and CLI sharing one core library (SwiftPM).

**Performance Goals**: none new; placement is a few arithmetic operations, as for the other positions.

**Constraints**: the six existing positions must be placed identically (SC-002); labeling needs no permission; no
network; public APIs only.

**Scale/Scope**: about ten source files (core model and painter, `dnm` help, app editor and settings names), their
tests, the README, four contract files and the release notes.

**Minimum macOS**: 27, unchanged. The feature uses nothing newer than what 0.5.0 already requires.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Check | Result |
|---|---|---|
| I. Public APIs only | Placement arithmetic and SwiftUI controls only; no new system interface | Pass |
| II. Never require SIP changes | Nothing touches SIP | Pass |
| III. Least permission | Labeling at a new position needs no permission, as at the old ones | Pass |
| IV. Local-only | No network or telemetry | Pass |
| V. Reversible changes | Remove and undo are position-independent; quickstart scenario 4 checks removal at each new position | Pass |
| VI. Distributable via Homebrew | No packaging change | Pass |
| VII. Tested | New unit and contract tests (research R6, R7); snapshot and legibility runs cover all nine through `Position.allCases`; live checks listed in quickstart.md | Pass |
| VIII. Public-repo hygiene | Synthetic geometries in tests; no personal data in docs | Pass |

Re-checked after Phase 1 design: unchanged, all pass. No complexity tracking needed.

## Project Structure

### Documentation (this feature)

```text
specs/016-nine-positions/
├── spec.md
├── plan.md              # this file
├── research.md          # R1 to R7
├── data-model.md        # Position, nine cases
├── quickstart.md        # validation scenarios, live check
├── contracts/
│   ├── cli.md           # --position, errors, completions, output (amends specs 001 and 007)
│   └── app-ui.md        # the editor grid and the Settings choice (amends spec 014)
├── checklists/
│   └── requirements.md
└── tasks.md             # /speckit-tasks, not yet written
```

### Source Code (repository root)

```text
Sources/
├── DesktopNameCore/
│   ├── Model/Label.swift                 # Position: three cases, grid order
│   └── Render/Painter.swift              # alignment(for:) exhaustive; middle-row placement
├── dnm/
│   └── Commands/SetCommand.swift         # --position help lists nine values
└── DesktopNameApp/
    ├── Editor/EditorView.swift           # PositionGrid: three rows from Position.allCases
    ├── Editor/StyleChips.swift           # chip alignment for the middle row
    └── Windows/SettingsWindowView.swift  # PositionName: Left, Center, Right

Tests/
├── DesktopNameCoreTests/PainterTests.swift          # fixed layouts of the six (R6); middle row (R1, R3)
├── DesktopNameCoreTests/LabelOptionsTests.swift     # parsing, case, error order
├── dnmTests/SetOptionsContractTests.swift           # set/show/list output with new positions
├── dnmTests/CompletionTests.swift                   # nine values offered
├── DesktopNameAppTests/SettingsTests.swift          # default position round-trip, names
└── SnapshotTests/                                   # unchanged; iterate Position.allCases (local only)

README.md, docs/release-notes/UNRELEASED.md
specs/001-labels-and-cli/contracts/cli.md, specs/007-shell-completions/contracts/cli.md,
specs/014-menu-bar-app/contracts/app-ui.md, specs/014-menu-bar-app/contracts/app-settings.md
```

**Structure Decision**: the existing single-package layout; every change lands in a file that already handles
positions. The amended contracts in specs 001, 007 and 014 are edited in the same change (documentation is part of
the change); this spec's `contracts/` records the delta and points to them.

## Order of work

1. R6's fixed-layout test for the six existing positions, passing on the current code (it guards SC-002).
2. Core: `Position` cases and order; `Painter` alignment and middle-row placement; their tests.
3. `dnm`: help text; contract tests for set, show, list, the error and completions.
4. App: grid, chip alignment, Settings names; their tests.
5. Docs, contracts, release notes (with the downgrade known gap); `just build`, `just test`, `just lint`,
   `just dead-code`; local snapshot and legibility runs; quickstart live check.
6. Before the merge: `just bump minor` (0.5.1 → 0.6.0), in its own commit; independent review.

## Complexity Tracking

None: the Constitution Check has no violations.
