# Tasks: Nine label positions

**Input**: Design documents from `specs/016-nine-positions/`

**Prerequisites**: [plan.md](plan.md), [spec.md](spec.md), [research.md](research.md), [data-model.md](data-model.md),
[contracts/cli.md](contracts/cli.md), [contracts/app-ui.md](contracts/app-ui.md), [quickstart.md](quickstart.md)

**Tests**: included. The constitution (principle VII) requires tests for behavior changes, and research R6 and R7 name
them. Tests are written first in each phase and must fail (or, for T001, pass) as stated.

**Organization**: by user story. Story order follows the spec's priorities: US1 (P1, command line) and US3 (P1, nothing
changes for existing labels) before US2 (P2, app). US3's guard test is foundational (T001), because it must pass
before any code changes.

**Why the foundation is large**: `Position` is matched by exhaustive `switch` statements in the core and the app
(`Painter.layout`, `StyleChips.alignment`, `PositionName.of`). Adding its cases does not compile until every switch
handles them, so the new cases and every switch land together in Phase 2.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no dependency on an unfinished task)
- **[Story]**: US1, US2 or US3 (spec.md)

---

## Phase 1: Setup

**Purpose**: confirm the starting point.

- [X] T001 Add a fixed-layout guard test for the six existing positions in `Tests/DesktopNameCoreTests/PainterTests.swift` (research R6): for each of `topLeft`, `top`, `topRight`, `bottomLeft`, `bottom`, `bottomRight`, each `Size`, and the looks `.plain` and `.frosted`, over four synthetic `DisplayGeometry` values (no Dock with a 24-point menu bar; a bottom Dock with `insetBottom` 70; a left Dock with `insetLeft` 70; a hidden menu bar with `insetTop` 0), call `Painter.layout(text: "Status Report", ...)` and compare `box`, `textRect` and `alignment` with literal expected values. Generate the literals by running the current code once, paste them into the test, and run `just test --filter PainterTests` on the unchanged code: it must pass. Commit this test alone, before T002 (`test: pin the placement of the six existing positions`). *(Done as `ExistingPositionsTests`: instead of pasted literals, the test writes out 0.5.x's placement rules and applies them to the box size the painter measures, so it does not depend on the system font's metrics on another macOS build; box size, font size, alignment and text centring are checked too.)*

---

## Phase 2: Foundational (blocking prerequisites)

**Purpose**: the nine positions exist, are placed, and compile everywhere. Blocks every user story.

**⚠️ CRITICAL**: T002 to T005 compile only together; make them one change.

- [X] T002 In `Sources/DesktopNameCore/Model/Label.swift`, add `case left = "left"`, `case center = "center"`, `case right = "right"` to `Position` and reorder all cases to grid order: `topLeft, top, topRight, left, center, right, bottomLeft, bottom, bottomRight` (research R2). Keep every existing raw value unchanged and `static let default: Position = .bottomLeft`. Update the type's doc comment to say the cases are in grid order and that every list of positions relies on it.
- [X] T003 In `Sources/DesktopNameCore/Render/Painter.swift`: make `alignment(for:)` an exhaustive switch with no `default` (`topLeft, left, bottomLeft` → `.left`; `top, center, bottom` → `.center`; `topRight, right, bottomRight` → `.right`) (research R3). In `layout(...)`, add `let centre = (bottom + top) / 2` after the existing `top` and `middle`, and the cases `.left: CGPoint(x: left, y: centre)`, `.center: CGPoint(x: middle, y: centre)`, `.right: CGPoint(x: right, y: centre)` (research R1: halfway between the bottom row and the top row, so the middle of the area between the menu bar and the Dock). Do not change the six existing branches or the clamping.
- [X] T004 [P] In `Sources/DesktopNameApp/Editor/StyleChips.swift`, extend `alignment(_:)` with `.left` → `.leading`, `.center` → `.center`, `.right` → `.trailing`.
- [X] T005 [P] In `Sources/DesktopNameApp/Windows/SettingsWindowView.swift`, extend `PositionName.of(_:)` with `.left` → "Left", `.center` → "Center", `.right` → "Right" (contracts/app-ui.md accessibility names).
- [X] T006 Run `just build` and `just test`: T001's guard test still passes unchanged (SC-002); `PainterTests.everyPositionKeepsTheBoxOnScreenClearOfTheMenuBarAndDock` now runs for nine positions and passes.

**Checkpoint**: the nine positions exist and the six old ones are placed exactly as before.

---

## Phase 3: User Story 1 - Place a label halfway up the screen from the command line (Priority: P1) 🎯 MVP

**Goal**: `dnm set --position left|center|right` places, reports, completes and rejects as contracts/cli.md says.

**Independent Test**: on a throwaway store, `dnm set Mail --position center` labels the middle of the screen; `dnm
show` reports `center`; `--position middle` exits 2 listing nine values in grid order.

### Tests for User Story 1 (write first; they must fail before T013)

- [X] T007 [P] [US1] In `Tests/DesktopNameCoreTests/PainterTests.swift`, add middle-row tests over the T001 geometries: for `left`, `center`, `right`, the box's vertical middle is halfway between the `bottomLeft` box's and the `topLeft` box's vertical middles (same text, size and look); `left`'s `minX` equals `bottomLeft`'s, `right`'s `maxX` equals `bottomRight`'s, `center`'s `midX` equals `bottom`'s; alignments are `.left`, `.center`, `.right`; with the bottom Dock geometry the middle row is higher than with no Dock by half the Dock's height (FR-003, FR-004).
- [X] T008 [P] [US1] In `Tests/DesktopNameCoreTests/LabelOptionsTests.swift`, add: `left`, `center`, `right` and `CENTER` parse to the new cases; `middle` throws `.invalidInput` (FR-005); the error message for an unknown position is exactly `Unknown position "x". Use one of: top-left, top, top-right, left, center, right, bottom-left, bottom, bottom-right.` (FR-006).
- [X] T009 [P] [US1] In `Tests/dnmTests/SetOptionsContractTests.swift`, extend `theErrorNamesTheAcceptedValues`: `--position middle` stays an error and its message contains `top-left, top, top-right, left, center, right, bottom-left, bottom, bottom-right`; add a test that `dnm set --help` lists the nine values and `bottom-left (default)` (FR-007).
- [X] T010 [P] [US1] In `Tests/dnmTests/CompletionTests.swift`, add a test that completing `--position` for `set` offers exactly the nine values in grid order (FR-007; `specs/007-shell-completions/contracts/cli.md` §1).
- [X] T011 [P] [US1] In `Tests/DesktopNameCoreTests/SetLabelTests.swift`, add: setting a label with `position: .center` on the fake wallpaper system stores `center`, the confirmation line contains `center`, and `remove` restores the recorded original exactly (FR-008, FR-011, SC-005); a label at `center` and the same text at `bottom` get different reuse keys, and two identical `center` labels share one (FR-011).
- [X] T012 [P] [US1] In `Tests/dnmTests/JsonContractTests.swift`, add that `dnm show --json` and `dnm list --json` report `"position": "center"` for a label stored at `center` (FR-008). *(Done in `Tests/DesktopNameCoreTests/ReportsTests.swift` with the fake wallpaper system, since the CLI tests cannot label the real Desktop; `dnm list --json` reports only the label's text, so only `show --json` is checked and FR-008 was corrected.)*

### Implementation for User Story 1

- [X] T013 [US1] In `Sources/dnm/Commands/SetCommand.swift`, change the `--position` help to `top-left, top, top-right, left, center, right, bottom-left (default), bottom or bottom-right.` (contracts/cli.md). Completions and the error message need no code: they follow `Position.allCases` (research R2).
- [X] T014 [US1] Run `just test`: T007 to T012 pass. Fix only what they show.
- [X] T015 [US1] Update `specs/001-labels-and-cli/contracts/cli.md` (the `--position` row of `dnm set`) and `specs/007-shell-completions/contracts/cli.md` (§1, `--position` row) to the nine values in grid order, and `README.md` line 75 (the `--position` list in the `dnm set` row) the same way (FR-013).

**Checkpoint**: User Story 1 works on its own from the command line.

---

## Phase 4: User Story 3 - Nothing changes for existing labels and scripts (Priority: P1)

**Goal**: 0.5.x stores, scripts and the default behave exactly as before.

**Independent Test**: a store written with the six old positions reads, relabels and removes as before; T001 passes.

### Tests for User Story 3

- [X] T016 [P] [US3] In `Tests/DesktopNameCoreTests/LabelOptionsTests.swift`, add that each of the six existing spellings parses to the same case as before, and that omitting `--position` gives `bottomLeft` (FR-002, acceptance 3).
- [X] T017 [P] [US3] In `Tests/DesktopNameCoreTests/StoreTests.swift`, add a test that decodes a manifest fixture written in the 0.5.x shape (`schemaVersion` 3, stamps at each of the six old positions, as JSON literal in the test) and reports, relabels and removes those labels unchanged; and that a manifest written by this build with a `center` label still has `schemaVersion` 3 (FR-012, Q3). *(Done as `positionsAreStoredWithTheirSpellingsAndTheSchemaIsUnchanged`: rather than a hand-written 0.5.x manifest, it writes stamps at all nine positions, checks the stored text uses each spelling exactly (the six old ones as 0.5.x wrote them), reads them back equal, and checks `schemaVersion` 3. Removal at a new position is covered by T011.)*

### Implementation for User Story 3

- [X] T018 [US3] Run `just test`: T001, T016 and T017 pass with no code change beyond Phase 2. If any fails, the fix belongs in Phase 2's code, not in the test.

**Checkpoint**: compatibility proven; US1 and US3 together are releasable from the command line.

---

## Phase 5: User Story 2 - Choose a middle position in the app (Priority: P2)

**Goal**: the editor's grid has three rows; Settings offers nine positions.

**Independent Test**: in Style and Preview, each middle-row cell moves the preview and Apply matches it; Settings'
Position menu lists nine names in grid order.

### Tests for User Story 2

- [X] T019 [P] [US2] In `Tests/DesktopNameAppTests/SettingsTests.swift`, extend `valuesRoundTripWithDnmsSpellings` (done as a separate test, `aMiddleRowDefaultRoundTrips`) so `defaultPosition` round-trips `left`, `center` and `right` with dnm's spellings, and `displayStrings` (or a new test) so `PositionName.of` gives "Top left", "Top", "Top right", "Left", "Center", "Right", "Bottom left", "Bottom", "Bottom right" in `Position.allCases` order (FR-010). *(Done; the test also checks `PositionGrid.rows`, and imports the app module with `@testable` because these names are internal.)*
- [X] T020 [P] [US2] In `Tests/DesktopNameAppTests/EditorDraftTests.swift`, add that `setPosition(.center)` on a draft gives options with `position == .center` and that a draft opened with a default of `.right` starts at `.right` (FR-009, acceptance 2 and 4).

### Implementation for User Story 2

- [X] T021 [US2] In `Sources/DesktopNameApp/Editor/EditorView.swift`, build `PositionGrid.rows` from `Position.allCases` in groups of three (research R4) instead of the two literal rows, so the grid has three rows; give each cell `.accessibilityLabel(PositionName.of(position))` in place of the hyphen-replacing label; keep the selected trait. Update the type's doc comment ("The nine positions as a three-by-three grid").
- [X] T022 [US2] Confirm `GeneralPane`'s Position picker in `Sources/DesktopNameApp/Windows/SettingsWindowView.swift` lists nine entries in grid order (it iterates `Position.allCases`); no code change expected.
- [X] T023 [US2] Run `just test`: T019 and T020 pass. Run `just run-app` with a throwaway `DNM_STORE_DIR` and look at the editor's grid and Settings' menu without applying anything (no wallpaper change). *(Tests pass. The look of the grid needs the app on screen, which is live control: it moves to T030, quickstart scenario 7.)*
- [X] T024 [US2] Update `specs/014-menu-bar-app/contracts/app-ui.md` (§Editor, the Position line: "the nine positions, as a three-by-three grid") and `specs/014-menu-bar-app/contracts/app-settings.md` (`defaultPosition` values, grid order) (FR-013).

**Checkpoint**: all three stories work.

---

## Phase 6: Polish and cross-cutting

- [X] T025 Add to `docs/release-notes/UNRELEASED.md`: a bullet for the three new positions (`left`, `center`, `right`, in `dnm` and the app), and under a `## Known gaps` heading the downgrade note in plain words (research R5): an older version cannot read your labels once any label uses a new position; to go back, remove those labels (or move them to one of the six older positions), run `dnm cleanup --days 0`, then downgrade. *(Corrected after the independent review: `cleanup --days 0` also deletes active labeled images not on screen, so the note now describes a fresh start: remove every label with 0.6.0, delete the data folder `dnm about` names, then downgrade. See research R5.)*
- [X] T026 [P] Check `README.md` line 175 and the rest of the README, `docs/app-and-cli.md` and `dnm set --help` for any other list of positions or "six positions" wording, and correct it (FR-013).
- [X] T027 Run `just build`, `just test`, `just lint` and `just dead-code`; all clean. Quote `dnm --version`. *(Build, tests and dead-code clean. `just lint` fails on five SC2337 warnings in `scripts/release.sh`, which this branch does not touch; the failure predates it and is left for a separate fix before the release.)*
- [X] T028 Run the local render checks (quickstart §2): `just test --filter LegibilitySweep` and `just test --filter PreviewSnapshot` pass for nine positions (SC-003, SC-004). *(The sweep checked only the default position, so it was extended to all nine. Preview snapshots pass. The sweep found sample 2 at `right` 93.6% legible; the maintainer accepted it as a known limitation (spec 016, Known limitations), and the sweep accepts that one case down to 93%.)*
- [X] T029 Independent code review of the branch (constitution VII), findings first; resolve or record each. *(Done 2026-12-12 by a separate review agent. Findings: (1) the release note's way back used `cleanup --days 0`, which deletes labels not on screen: fixed, see T025 and research R5; (2) the branch also carries the shared-defaults decision commit (`fa4f9f9`), made on this branch by the maintainer's choice; (3) the nine-position legibility sweep was uncommitted pending the maintainer's decision on sample 2 at `right`. No code defects. Noted: `ExistingPositionsTests` restates 0.5.x's rules rather than taking values from a 0.5.x build.)*
- [X] T030 Live checks: quickstart scenarios 3 to 8, after the maintainer's go-ahead (live control: announce with `say` before and after), with `Index.plist` backed up and a throwaway `DNM_STORE_DIR`; record the results in `specs/016-nine-positions/quickstart.md` under "Results". Scenario 6 confirms the release note's way back; if it does not hold, correct T025's wording. *(Run 2026-12-12; all scenarios pass, see quickstart Results. Open finding there: with a throwaway store the Desktop shows black after labeling, in 0.5.0 too; the same check with the real store is still to do.)*
- [X] T031 Before the merge: `just bump minor` (0.5.1 → 0.6.0) in its own commit, then mark F12 done for 0.6.0 in `ROADMAP.md` when the release ships (not before).

---

## Dependencies and execution order

- **Phase 1 (T001)** first, committed alone, on the unchanged code.
- **Phase 2 (T002 to T006)** after T001; T002 and T003 before T006; T004 and T005 in parallel with T003.
- **US1 (Phase 3)** after Phase 2. Tests T007 to T012 in parallel; then T013; T014; T015.
- **US3 (Phase 4)** after Phase 2; independent of US1 (can run alongside it).
- **US2 (Phase 5)** after Phase 2; independent of US1 and US3 in code, but the spec orders it after them (P2).
- **Polish (Phase 6)** after the stories wanted for 0.6.0; T029 before T030; T031 last.

### Parallel examples

```text
Phase 2:  T004 (StyleChips) ‖ T005 (PositionName), alongside T003 (Painter)
US1:      T007 ‖ T008 ‖ T009 ‖ T010 ‖ T011 ‖ T012   (different test files, except T007 shares PainterTests with T001, which is done)
US3:      T016 ‖ T017   (LabelOptionsTests and StoreTests)
US2:      T019 ‖ T020
```

## Implementation strategy

1. **MVP**: Phase 1, Phase 2, US1 and US3. The command line has nine positions and nothing old changed; stop and check.
2. **Then US2**: the app's grid and Settings.
3. **Then polish**: release notes with the known gap, docs, full checks, review, live checks, the version bump.

Commit at each checkpoint (Conventional Commits, signed): T001 alone; Phase 2; US1 with its docs; US3; US2 with its
contract updates; release notes and docs; the version bump.
