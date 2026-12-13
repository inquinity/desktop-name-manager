# Tasks: Shared label defaults and a Defaults pane

**Input**: Design documents from `specs/017-shared-defaults/`

**Prerequisites**: [plan.md](plan.md), [spec.md](spec.md), [research.md](research.md), [data-model.md](data-model.md),
[contracts/cli.md](contracts/cli.md), [contracts/app-ui.md](contracts/app-ui.md), [quickstart.md](quickstart.md)

**Tests**: included. The constitution (principle VII) requires tests for behavior changes, and research R10 names
them. In each phase the tests are written first and must fail before the code that makes them pass.

**Organization**: by user story (spec.md). US2 (P1, `dnm` follows the defaults) comes before US1 (P1, the Defaults
pane): it is the smallest complete slice, needs no interface, and proves the core rule the pane relies on. US3 (P2,
relabel keeps options) and US4 (P3, showing the defaults) follow.

**Store safety**: development builds use their own data folder (ending in `.dev`), so they never touch the store
the installed release uses (plan.md, corrected). Live checks still use a throwaway `DNM_STORE_DIR`.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no dependency on an unfinished task)
- **[Story]**: US1 to US4 (spec.md)

---

## Phase 1: Setup

**Purpose**: settle how development builds meet the maintainer's real store.

- [X] T001 Settle how development builds meet the maintainer's store before building. *(2026-12-12: no risk: development builds keep their data in the `.dev` data folder, apart from the installed 0.5.0's. The maintainer switched to the 0.6.0 development app as the app started at login, and `~/mac-config/bin/dnm` links to `build.noindex/debug/dnm`, so the terminal's `dnm` is the latest development build. The earlier hazard note was wrong and is corrected in plan.md.)*

---

## Phase 2: Foundational (blocking prerequisites)

**Purpose**: the defaults exist in the store and the core resolves options from them. Blocks every story.

### Tests for the foundation

- [X] T002 [P] Create `Tests/DesktopNameCoreTests/LabelDefaultsTests.swift`: (a) `Choice<Look>` and `Choice<TextColor>` encode as `"automatic"` or the value's existing spelling (`"halo"`, `"light"`, `"#1A2B3C"`) and decode the same, case-insensitively; (b) `LabelDefaults` with all four fields encodes as `{"style":…,"textColor":…,"position":…,"size":…}`, and with none as `{}`; (c) decoding `{"style":"glow","position":"center"}` gives position `center`, style not chosen, and `unreadable == ["style"]`; (d) `unreadable` is never encoded; (e) the source of each option is `app` when present and readable, else `built-in` (data-model.md, LabelDefaults rules).
- [X] T003 [P] In `Tests/DesktopNameCoreTests/StoreTests.swift`: change the spec 016 assertion that the version stays 3 to `Manifest.currentSchemaVersion == 4`; add (a) a format 3 manifest JSON (no `defaults`) reads with `defaults == nil` and is saved as format 4 by the next `transaction`, labels unchanged; (b) a format 5 manifest is refused with `DnmError.newerManifest(found: 5, supported: 4)`; (c) a manifest whose `defaults` is `"oops"` (not an object) reads with `defaults == nil`, every label intact, and a flag that the defaults were unreadable; (d) `defaults: {}` round-trips as present-and-empty, distinct from absent (data-model.md, Manifest states).
- [X] T004 [P] In `Tests/DesktopNameCoreTests/LabelOptionsTests.swift`: `--style automatic` and `--color automatic` (any case) parse to `.automatic`; unspecified options stay unspecified; the unknown-value errors list `automatic` first (`Use one of: automatic, plain, halo, frosted.`; for color, `automatic, light, dark or #RRGGBB`) (research R4, contracts/cli.md).
- [X] T005 [P] Create resolution tests in `Tests/DesktopNameCoreTests/SetLabelTests.swift` (new `@Suite` "Options from the defaults"), on a temporary store with the fake wallpaper system, for an unlabeled Desktop: (a) no defaults, empty request → automatic style and color, `bottom-left`, `medium`, `automatic == [.look, .textColor]` as today (the renderer marks only style and color automatic; corrected during implementation); (b) defaults Frosted, Light, `center`, Large, empty request → those four, none automatic; (c) same defaults, request size Small → Small and the other three defaults; (d) defaults style Frosted, request style `.automatic` → style chosen by the picker and recorded automatic; (e) defaults chosen as `.automatic` style → automatic; (f) the reuse key of (b) equals that of an explicit request with the same four values (research R3).

### Implementation for the foundation

- [X] T006 Create `Sources/DesktopNameCore/Model/LabelDefaults.swift` with `public enum Choice<Value>` (`automatic`, `fixed(Value)`), `Codable` as a single string for `Look` and `TextColor` using the existing spellings; `public struct OptionRequest` (`style: Choice<Look>?`, `textColor: Choice<TextColor>?`, `position: Position?`, `size: Size?`, `nil` = unspecified) with `init(given: LabelOptions)` (a `nil` field stays unspecified: what `dnm` and the existing tests mean) and `init(complete: LabelOptions)` (a `nil` style or color becomes `.automatic`: what the editor means); `public struct LabelDefaults` (four optional fields, `nil` = not chosen; transient `unreadable: Set<LabelOption>`; per-field lenient `init(from:)`; `encode(to:)` writes only chosen fields; `func source(of: LabelOption) -> Source` with `enum Source { app, builtIn }`). Make T002 pass.
- [X] T007 In `Sources/DesktopNameCore/Model/Stamp.swift`, add `public var defaults: LabelDefaults?` to `Manifest` (init parameter defaulting to `nil`), decode it with `try?` so a malformed value reads as `nil` and sets a transient `defaultsUnreadable: Bool` (not encoded), encode it only when non-nil, and set `currentSchemaVersion = 4`. Make T003 pass. *(Done; a `defaults` value that is not an object reads as set-but-empty, not absent, so the one-time carry-over never writes over it; data-model.md updated.)*
- [X] T008 *(Done as `OptionRequest.parse` in `Model/LabelDefaults.swift`, reusing `LabelOptions.parse` for position and size; `LabelOptions.parse` stays for the app's settings until T024.)* In `Sources/DesktopNameCore/Model/LabelOptionParsing.swift`, accept `automatic` for style and color and return an `OptionRequest` from a new `parseRequest(style:color:position:size:)`; keep `parse(...)` only if a caller still needs it, else remove it. Update the error messages to list `automatic` first (contracts/cli.md). Make T004 pass.
- [X] T009 In `Sources/DesktopNameCore/Operations/SetLabel.swift`, add `setLabel(_ text: LabelText, request: OptionRequest, on display: Display)`; keep `setLabel(_:options:on:)` as `setLabel(text, request: OptionRequest(given: options), on:)` so the 28 test files that call it keep compiling. In `performSetLabel`, after reading the manifest, resolve the request to `LabelOptions` option by option: given → stored default if chosen → built-in (data-model.md, Resolution, steps 1, 3, 4; step 2, the relabel, is T029); build the reuse key and render from the resolved options. Make T005 pass; every existing test passes.
- [X] T010 Create `Sources/DesktopNameCore/Operations/LabelDefaultsStore.swift` (done as an extension on `Store`; tests in `SetLabelTests.swift`'s "Options from the defaults" suite): `func labelDefaults() throws -> LabelDefaults` (read-only, no lock; `LabelDefaults()` when absent), `func setLabelDefaults(_:)` and `func resetLabelDefaults()` (one `transaction` each; reset writes an empty `LabelDefaults`, never `nil`), and `func hasEverSetDefaults() -> Bool` (`defaults != nil`). Add their tests to `LabelDefaultsTests.swift`.
- [X] T011 Run `just build` and `just test`; all pass. Commit (`feat: keep label defaults in the store and resolve options from them`).

**Checkpoint**: the core uses stored defaults for options left out; nothing visible yet.

---

## Phase 3: User Story 2 - The command line follows the same defaults (Priority: P1)

**Goal**: `dnm set` takes the stored defaults for options left out; `automatic` can be named.

**Independent Test**: on a throwaway store, write defaults (with the core API in a test, or with the app later), run
`dnm set Mail`; `dnm show` reports them. `dnm set Mail --size small` overrides one.

### Tests for User Story 2

- [X] T012 [P] [US2] *(Adapted: the `dnm` contract tests run the real binary and must not change the wallpaper, so the labeling cases (defaults applied, `--size small`, `--style automatic`, no defaults as 0.5.x) are covered in the core's "Options from the defaults" suite through the same `setLabel(_:request:on:)` that `dnm set` calls; the contract tests check the errors and help.)* In `Tests/dnmTests/SetOptionsContractTests.swift`: with a store holding defaults Frosted, Light, `center`, Large, `dnm set Mail` prints `(frosted, light text, center, large)`; `--size small` changes only the size; `--style automatic` gives an automatic style; with no defaults the line is exactly as in 0.5.x (SC-003); `--style glow` exits 2 listing `automatic` first; `dnm set --help` contains the words of contracts/cli.md §Help text, including "A script that must place a label the same way on every Mac names every option."
- [X] T013 [P] [US2] In `Tests/dnmTests/CompletionTests.swift`: zsh and bash completions offer `automatic` first for `--style` and `--color`.
- [X] T014 [P] [US2] *(Done in `SetLabelTests.swift`, `SetLabelDefaultsOnSeveralDisplaysTests`.)* In `Tests/DesktopNameCoreTests/DisplayBatchTests.swift`: labeling two displays in one command with options left out gives both labels the stored defaults (spec US2 scenario 7).

### Implementation for User Story 2

- [X] T015 [US2] In `Sources/dnm/Commands/SetCommand.swift`, build an `OptionRequest` with `parseRequest` and call `setLabel(_:request:on:)`; replace the four option help strings with contracts/cli.md §Help text and add the discussion sentence. In `Sources/dnm/Completions.swift` (and `Completions.values(of:)` for `Look`), offer `automatic` first for `--style` and `--color`. Make T012 to T014 pass.
- [X] T016 [US2] *(The README gained a Defaults section describing the whole rule, including US3's relabel step, which lands on this branch.)* Update `specs/001-labels-and-cli/contracts/cli.md` (`dnm set` options, the order of choice, help, store format 4) and `specs/007-shell-completions/contracts/cli.md` §1 (`automatic`) per contracts/cli.md; update the README's `dnm set` option table and add a short "Defaults" paragraph: options left out follow the Desktop's label, then the defaults chosen in the app, then the built-in ones; a script that must look the same everywhere names its options (FR-011).
- [X] T017 [US2] `just test`; commit (`feat(dnm): follow the label defaults for options left out`).

**Checkpoint**: `dnm` follows defaults written to the store.

---

## Phase 4: User Story 1 - Choose my defaults once, in one place (Priority: P1)

**Goal**: a Defaults pane after General edits the stored defaults; the main window and the editor use them; 0.5.x
choices carry over once.

**Independent Test**: on a throwaway store, set defaults in the pane, label from the main window: the label has them;
Style and Preview on an unlabeled Desktop opens on them.

### Tests for User Story 1

- [X] T018 [P] [US1] Create `Tests/DesktopNameAppTests/LabelDefaultsModelTests.swift` for a new `LabelDefaultsModel` on a temporary store: it shows built-in values when nothing is chosen; setting style, color (including a custom color), position and size writes them to the store (read back with `labelDefaults()`); `reset()` stores an empty `LabelDefaults` and `canReset` turns false; `reload()` after the store changes elsewhere shows the new values; an unreadable entry shows the built-in value and is replaced by a choice.
- [X] T019 [P] [US1] In `Tests/DesktopNameAppTests/SettingsTests.swift`, add the carry-over (research R6): preferences holding `defaultLook = "halo"`, `defaultPosition = "top"` and a store with no `defaults` → after `carryOverLegacyDefaults(store:usingDefaultLocation: true)` the store holds style Halo and position `top` (chosen), color and size not chosen, and both preference keys are removed; run again → nothing changes; with `usingDefaultLocation: false` (as with `DNM_STORE_DIR`) nothing is copied or removed; with a store whose `defaults` is `{}` nothing is copied; `defaultLook = "automatic"` becomes `.automatic` (chosen). Remove the tests of the four removed `AppSettings` properties.
- [X] T020 [P] [US1] *(The reuse key holds the original's path, so two rigs are compared by label and image instead.)* In `Tests/DesktopNameAppTests/QuickLabelTests.swift`: on an unlabeled Desktop with stored defaults, applying "Mail" gives the same `Label` (options and reuse key) as `setLabel(_:request: OptionRequest(), on:)` (SC-001); `QuickLabel` no longer takes a `defaults:` argument.
- [X] T021 [P] [US1] *(Done in `LabelingTests.swift`, through the real controller: `EditorDraft` keeps its `defaults:` and the controller's `newLabelOptions()` supplies them.)* In `Tests/DesktopNameAppTests/EditorDraftTests.swift`: a draft opened on an unlabeled Desktop with stored defaults starts on them, resolved to `LabelOptions` (built-in where not chosen); on a labeled Desktop it starts on the label's options (unchanged); Apply sends `OptionRequest(complete:)`.
- [X] T022 [P] [US1] *(Done in `LabelDefaultsModelTests.swift`.)* In `Tests/DesktopNameAppTests/PaneTests.swift`: `SettingsPane.allCases` is `general, defaults, cleanUp, configuration, displays, labels, about`.

### Implementation for User Story 1

- [X] T023 [US1] Create `Sources/DesktopNameApp/Model/LabelDefaultsModel.swift` (`@MainActor @Observable`): wraps the core's defaults API (T010) for the store in use; exposes the effective `LabelOptions` for the editor (built-in where not chosen), per-option values for the pane, `canReset`, `reset()`, `reload()`. Make T018 pass.
- [X] T024 [US1] In `Sources/DesktopNameApp/Model/AppSettings.swift`, remove `defaultLook`, `defaultColor`, `defaultPosition`, `defaultSize` and `newLabelOptions`; add `static func carryOverLegacyDefaults(from: UserDefaults, store: Store, usingDefaultLocation: Bool)` per research R6 (copy only when the store's `defaults` is absent and the location is the default one; remove the keys only after the transaction succeeds). Make T019 pass.
- [X] T025 [US1] *(The editor reads `LabelingController.newLabelOptions()` when it opens, so no store watcher is needed; Settings › Defaults re-reads the store each time it is shown.)* In `Sources/DesktopNameApp/Model/QuickLabel.swift`, drop the `defaults:` parameter: a new label sends an empty `OptionRequest()`; a relabel sends `OptionRequest(complete: LabelOptions(keeping:))`, so an automatic style stays automatic instead of taking a default (the core rule takes this over in T031). In `Sources/DesktopNameApp/Model/LabelingController.swift`, add `apply(_:request:on:)`. In `Sources/DesktopNameApp/Model/EditorDraft.swift`, Apply sends `OptionRequest(complete:)`. Update `Sources/DesktopNameApp/Main/MainWindowModel.swift` and `Sources/DesktopNameManager/PopoverPresenter.swift` (the editor gets `LabelDefaultsModel`'s effective options; the store watcher also calls `reload()`). Make T020 and T021 pass.
- [X] T026 [US1] *(The pane is `Sources/DesktopNameApp/Windows/DefaultsPane.swift`.)* In `Sources/DesktopNameApp/Main/MainWindowModel.swift`, add `case defaults` after `general` in `SettingsPane` (title "Defaults", an SF Symbol such as `slider.horizontal.3`). In `Sources/DesktopNameApp/Windows/SettingsWindowView.swift`, remove the New Labels section from the General pane and add `DefaultsPane` per contracts/app-ui.md §Settings › Defaults: the note, Style (segmented: Automatic, Plain, Halo, Frosted), Color (the editor's segmented control and color well), Position (the editor's `PositionGrid`, same accessible names), Size (the editor's segmented control), "Reset to built-in defaults" (disabled when `!canReset`). Make T022 pass.
- [X] T027 [US1] Run the carry-over at app start in `Sources/DesktopNameManager/` (where the store is opened), passing `usingDefaultLocation: ProcessInfo.processInfo.environment["DNM_STORE_DIR"] == nil`.
- [X] T028 [US1] Update `specs/014-menu-bar-app/contracts/app-ui.md` (sidebar order, General without New Labels, the Defaults pane, the editor and main window rules) and `contracts/app-settings.md` (remove the four keys; note the one-time move into the store); `just test`; commit (`feat(app): add the Defaults pane and use the shared defaults`).

**Checkpoint**: the app edits and uses the shared defaults; `dnm` and the main window agree.

---

## Phase 5: User Story 3 - New text keeps the label's look (Priority: P2)

**Goal**: a relabel keeps the label's options in `dnm` too, through one core rule.

**Independent Test**: `dnm set Mail --style halo --position top`, then `dnm set Email`: halo at `top`.

### Tests for User Story 3

- [X] T029 [P] [US3] In `Tests/DesktopNameCoreTests/ReplaceLabelTests.swift`: a label Halo, Light, `top`, Large, relabeled with an empty request, keeps all four; with request position `right`, keeps the other three; a label whose style was automatic stays automatic and is picked again for the new text; stored defaults do not apply to a relabel (data-model.md, Resolution step 2). Update existing tests there that expect a relabel to reset omitted options (spec 001's superseded answer).
- [X] T030 [P] [US3] *(Adapted as T012: the contract tests never label; covered by `ReplaceLabelTests` through the core rule `dnm set` uses, and by quickstart scenario 3 live.)* In `Tests/dnmTests/SetOptionsContractTests.swift`: `dnm set Email` on a Desktop labeled Halo at `top` prints `(halo, …, top, …)`.

### Implementation for User Story 3

- [X] T031 [US3] *(Also: `ReuseKey` keys the built-in position and size as left out, as 0.5.x did, so a relabel that now states them still reuses the same image; `SettleTests` and a confirmation test that relied on the old reset now name the size they need.)* In `Sources/DesktopNameCore/Operations/SetLabel.swift`, add step 2 of the resolution: when the Desktop's label is being replaced, take each unspecified option from the replaced label, keeping options recorded in `Label.automatic` automatic (the rule of `LabelOptions(keeping:)` in `QuickLabel.swift`, moved to the core). In `Sources/DesktopNameApp/Model/QuickLabel.swift`, send an empty request on relabel too and delete `LabelOptions(keeping:)`. Make T029 and T030 pass; `QuickLabelTests` still pass.
- [X] T032 [US3] Annotate spec 001's relabel answer in `specs/001-labels-and-cli/spec.md` Clarifications as superseded by spec 017 FR-009 (replace "To be superseded in 0.6.0" with "Superseded by spec 017"); `just test`; commit (`feat: keep a label's options when its text changes`).

**Checkpoint**: relabeling behaves the same in both interfaces.

---

## Phase 6: User Story 4 - See which defaults are in effect (Priority: P3)

**Goal**: `dnm check`, its JSON and the Configuration pane show the defaults and their source.

**Independent Test**: choose defaults; `dnm check` lists them as chosen in the app; reset; listed as built in.

### Tests for User Story 4

- [X] T033 [P] [US4] In `Tests/DesktopNameCoreTests/AboutCheckTests.swift`: the report has a "Label defaults" item right after "Aliases", state `info`, detail as contracts/cli.md (for example `frosted (chosen in the app), automatic text color (built in), center (chosen in the app), large (chosen in the app)`); with an unreadable entry the state is `attention`, the detail ends with `<option> could not be read; the built-in one is used.`, and `fix` is `Choose it again in the app's Settings › Defaults.`; with a malformed `defaults` object the item says the defaults could not be read.
- [X] T034 [P] [US4] *(Done in `SetOptionsContractTests.swift`, beside the existing check test.)* In `Tests/dnmTests/JsonContractTests.swift`: `dnm check --json` has a top-level `defaults` object with `style`, `textColor`, `position`, `size`, each `{ "value", "source": "app" | "built-in" }`, and the existing `items` unchanged in shape.
- [X] T035 [P] [US4] *(Done in `LabelDefaultsModelTests.swift`, `ConfigurationDefaultsTests`.)* In `Tests/DesktopNameAppTests/SettingsTests.swift` (or a Configuration test): `ConfigurationSummary` carries the four defaults with "chosen" or "built in", matching the core report.

### Implementation for User Story 4

- [X] T036 [US4] *(One `DefaultsInEffect` value in the core feeds the line, the JSON and the app. Also: `dnm set --help` now uses contracts/cli.md's words, which name the Desktop's current label first.)* In `Sources/DesktopNameCore/Operations/Check.swift`, add `defaultsItem()` after `aliasesItem()` and a `defaults` field on `CheckReport` (encoded as the JSON object of contracts/cli.md); read with `labelDefaults()`, no lock. Make T033 and T034 pass.
- [X] T037 [US4] In `Sources/DesktopNameApp/Model/ConfigurationSummary.swift` and the Configuration pane in `Sources/DesktopNameApp/Windows/SettingsWindowView.swift`, show the "Label defaults" group read-only with a "Change…" link to the Defaults pane (contracts/app-ui.md). Make T035 pass.
- [X] T038 [US4] Update `specs/001-labels-and-cli/contracts/cli.md` §`dnm check` (the item and the JSON object) and `specs/014-menu-bar-app/contracts/app-ui.md` §Configuration; `just test`; commit (`feat: show the label defaults in check and Configuration`).

**Checkpoint**: all four stories work.

---

## Phase 7: Polish and cross-cutting

- [X] T039 Add to `docs/release-notes/UNRELEASED.md`: (a) the Defaults pane; (b) `dnm` follows the defaults chosen in the app for options left out, and `--style automatic` / `--color automatic`; (c) new text keeps a label's look in `dnm` as in the app; (d) for scripts, in plain words: a script that must place a label the same way on every Mac names every option (FR-016); (e) `dnm check` and Configuration show the defaults. Rewrite the Known gaps entry (research R9): an older version refuses the data of 0.6.0 with "newer than this tool understands"; the way back is unchanged (remove every label with 0.6.0, delete the data folder `dnm about` names, install the older version).
- [X] T040 [P] Update the superseded records: `specs/014-menu-bar-app/spec.md` FR-018 and Clarifications (point to spec 017 as built), `specs/016-nine-positions/spec.md` FR-012 (the store version is raised by spec 017 FR-013), `docs/app-and-cli.md` (the defaults row: shared since 0.6.0), and `ROADMAP.md` F13 (keep "0.6.0"; mark done only when the release ships).
- [X] T041 [P] *(Also corrected: spec 014 data-model.md's AppSettings table and spec 016's contract heading for the old Position menu. `dnm about` names no format number.)* Check the README, `docs/`, `dnm about` and help texts for any other mention of the store format number, the New Labels section, or "the app's defaults apply to the app only", and correct them (FR-017).
- [X] T042 *(2026-12-12: build, 594 tests (86+2+440+84, with the 22 script tests), lint and dead-code clean, the last on an index refreshed by a native build: `scripts/outskirts.sh` does not build, by design (it runs inside a build pipeline), so a standalone run needs a fresh native build first.)* Run `just build`, `just test`, `just lint` and `just dead-code`; all clean (the removed `AppSettings` properties and `LabelOptions(keeping:)` leave no dead code). Quote `dnm --version`.
- [X] T043 *(2026-12-12, independent review by a subagent. Important: the release notes were malformed by an edit that matched "## Known gaps" inside the file's comment, dropping the spec 016 note; rebuilt from the last good copy, FR-016 script note made explicit, `just notes` composes. Nits fixed: the custom color well saves once it settles and only a new #RRGGBB; the pane reloads when the window becomes key and shows the stored custom color; ReuseKey comment says 0.5.x app images are re-rendered once, never wrong; the prototype applies with `OptionRequest(complete:)`; unused `labelDefaultsUnreadable()` and `effectiveOptions` removed; an empty `DNM_STORE_DIR` counts as the usual location; README notes that a new Desktop's copied label keeps its look; tests added for Automatic on a relabel in the editor and for `"defaults": null` (now read as never set). Accepted: the carry-over runs one store transaction at launch on the main thread, a wait only while `dnm` holds the lock; a failed carry-over write is not unit-tested (keys stay, retried next launch).)* Independent code review of the branch (constitution VII), findings first; resolve or record each here.
- [X] T044 *(2026-12-12: scenarios 1 to 7 pass; see quickstart.md Results. Scenario 8 waits for the install. Follow-up decision: the defaults' source is no longer shown.)* Live checks: quickstart scenarios 1 to 7, after the maintainer's go-ahead (live control: announce with `say` before and after), with `Index.plist` backed up and throwaway stores only; record the results in `specs/017-shared-defaults/quickstart.md` under "Results". Scenario 8 waits for the 0.6.0 install.

---

## Dependencies and execution order

- **Phase 1 (T001)** before any build of this branch.
- **Phase 2 (T002 to T011)**: tests T002 to T005 in parallel; then T006 → T007 → T008 → T009 → T010 → T011.
- **US2 (Phase 3)** after Phase 2.
- **US1 (Phase 4)** after Phase 2; independent of US2 in code (it can run alongside), but the pane is easier to check
  once `dnm` follows the defaults.
- **US3 (Phase 5)** after Phase 2; T031 touches `SetLabel.swift` (after T009) and `QuickLabel.swift` (after T025), so
  it runs after US1.
- **US4 (Phase 6)** after Phase 2 (needs T010); T037 after T026 (same file).
- **Polish (Phase 7)** last; T043 before T044.

### Parallel examples

```text
Phase 2:  T002 ‖ T003 ‖ T004 ‖ T005
US2:      T012 ‖ T013 ‖ T014
US1:      T018 ‖ T019 ‖ T020 ‖ T021 ‖ T022
US3:      T029 ‖ T030
US4:      T033 ‖ T034 ‖ T035
Polish:   T040 ‖ T041
```

## Implementation strategy

1. **MVP**: Phase 1, Phase 2 and US2. Stored defaults drive `dnm`; checked with a test-written store.
2. **Then US1**: the Defaults pane, the carry-over, the main window and the editor on the shared defaults.
3. **Then US3 and US4**: relabel in the core; the defaults in `check` and Configuration.
4. **Then polish**: release notes, superseded records, full checks, review, live checks.

Commit at each checkpoint (Conventional Commits, signed): the foundation; US2 with its docs; US1 with its contracts;
US3; US4; release notes and docs.
