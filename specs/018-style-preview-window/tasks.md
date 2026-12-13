# Tasks: Style and Preview in its own window

**Input**: Design documents from `specs/018-style-preview-window/`

**Prerequisites**: [plan.md](plan.md), [spec.md](spec.md), [research.md](research.md), [data-model.md](data-model.md),
[contracts/app-ui.md](contracts/app-ui.md), [quickstart.md](quickstart.md)

**Tests**: included (principle VII, research R9). Model tests are written with or before the code they cover; window,
menu and Space glue is checked live (quickstart.md).

**Organization**: by user story. US1 (the window) and US2 (the display menu) are both P1 and share the model work in
Phase 2; US3 (Defaults and back, P2) and US4 (Window menu, P3) follow.

## Format: `[ID] [P?] [Story] Description`

---

## Phase 1: Setup

- [X] T001 Confirm the branch `018-style-preview-window` builds and tests clean before changes (`just build`, `just test`).

---

## Phase 2: Foundational (blocking prerequisites)

**Purpose**: an editor draft whose display can change, and the display list. Blocks every story.

### Tests

- [X] T002 [P] *(The two-display cases live in `EditorSessionTests.swift`, which drives the draft through the session as the window does.)* In `Tests/DesktopNameAppTests/EditorDraftTests.swift` add a two-display rig and tests: (a) `switchDisplay(to:currentLabel:origin:)` keeps text, style, color, position and size, goes through `loading` and previews the other wallpaper; (b) `reload(currentLabel:origin:)` after the shown wallpaper changes keeps the edits and shows the new picture, and with the same wallpaper and label changes nothing; (c) Apply and Remove act on the display chosen when pressed (data-model.md rule 3, SC-005); (d) `replaces` is "Replaces ‘Mail’." when the chosen display has the label "Mail", nil without; (e) `notice` is cleared by the next edit.
- [X] T003 [P] Create `Tests/DesktopNameAppTests/EditorDisplaysTests.swift`: entries left to right by frame (higher first on a shared left edge); title is the first active alias, else the name; `isMenu` only with two or more displays and separate Spaces; `target(for:)` gives the main display with separate Spaces off; `next(after:)` wraps and is nil when not a menu; `fallback` picks the window's display, else the main one, with "<name> was disconnected." (data-model.md EditorDisplays).

### Implementation

- [X] T004 *(Done as `makesSamePicture(as:)`, which leaves out the bookmark, since a fresh one is made at each read.)* Make `PreviewOrigin` `Equatable` (public) in `Sources/DesktopNameCore/Operations/Preview.swift`, so a reload can tell an unchanged wallpaper.
- [X] T005 In `Sources/DesktopNameApp/Model/EditorDraft.swift`: `display` and `currentLabel` become `private(set) var`; `EditorActions` closures take the display (`apply(display, text, options)`, `remove(display)`) with a convenience initializer for the two-argument form; add `switchDisplay(to:currentLabel:origin:) async`, `reload(currentLabel:origin:) async` (skipped while applying, removing or closed; a load generation drops stale results), `notice` (set by `showNotice`, cleared by any edit) and `replaces`.
- [X] T006 Create `Sources/DesktopNameApp/Model/EditorDisplays.swift` per data-model.md (entries from `(Display, CGRect)` pairs, aliases and the separate-Spaces flag).
- [X] T007 Update `prototype/editor/main.swift` and existing callers for the `EditorActions` change; `just build` and `just test` pass.

---

## Phase 3: User Story 1 - Keep Style and Preview open while I work (P1)

**Goal**: one ordinary window, opened from the main window and the editor hotkey. **Independent test**: quickstart 1, 2.

- [X] T008 [US1] Create `Sources/DesktopNameApp/Model/EditorSession.swift`: owns the window's `EditorDraft` and `EditorDisplays`; `open(for:)` starts a draft (label's own options, else `controller.newLabelOptions()`) or, when open, chooses the display; `choose(_:)`, `next()`, `spaceChanged()` (re-read at once and at 0.5, 1, 1.5 and 2 s), `displaysChanged(_:windowDisplay:)`; tests in `Tests/DesktopNameAppTests/EditorSessionTests.swift` for open, reopen-chooses, next and the fallback.
- [X] T009 [US1] Create `Sources/DesktopNameManager/EditorWindowController.swift`: one titled window (`.titled, .closable, .miniaturizable, .fullSizeContentView`) titled "Style and Preview", `collectionBehavior` `.canJoinAllSpaces` and `.fullScreenAuxiliary`, frame autosave `StyleAndPreview` with the on-screen check (R7), counted by `DockPresence`; observes `NSWorkspace.activeSpaceDidChangeNotification` and `NSApplication.didChangeScreenParametersNotification`; closes when the draft reaches `closed`.
- [X] T010 [US1] In `Sources/DesktopNameManager/PopoverPresenter.swift` remove the editor page, `editorClosesWindow` and the editor branch of `hotkey`; the main window's "Style and Preview…" closes the panel and opens the window for the panel's display; the main hotkey keeps its behavior. Wire the editor hotkey in `AppDelegate.swift` to the window (FR-011).
- [X] T011 [US1] `EditorView` takes an optional header view and a Use-as-Defaults hook; the window passes them; the panel no longer shows the editor.

---

## Phase 4: User Story 2 - Choose which display's Desktop it labels (P1)

**Independent test**: quickstart 3, 4, 5, 6.

- [X] T012 [US2] In `Sources/DesktopNameApp/Editor/EditorView.swift` add the header: a menu of `EditorDisplays.entries` when `isMenu`, else the name as text; the "Replaces" line and the notice under it.
- [X] T013 [US2] Wire the menu choice, the Space change and the screen-parameter change from `EditorWindowController` to `EditorSession`.

---

## Phase 5: User Story 3 - Go from my defaults to a preview and back (P2)

**Independent test**: quickstart 7.

- [X] T014 [P] [US3] *(Covered in `EditorSessionTests.swift`: `useAsDefaultsSavesTheFourButNotTheText`, `automaticIsSavedAsAutomatic`.)* In `Tests/DesktopNameAppTests/LabelDefaultsModelTests.swift`: `setAll` writes all four in one save (one manifest write) and `matches` is true afterwards; a Defaults pane model sharing the instance shows the values.
- [X] T015 [US3] Add `setAll(style:textColor:position:size:)` and `matches(...)` to `Sources/DesktopNameApp/Model/LabelDefaultsModel.swift`.
- [X] T016 [US3] "Use as Defaults" in `EditorView` (left of Cancel), off while `matches`; "Saved as defaults." for 3 seconds; a failure shows the sentence.
- [X] T017 [US3] "Open Style and Preview…" in `Sources/DesktopNameApp/Windows/DefaultsPane.swift` below Reset, through an action on `SettingsModel` set by `AppDelegate` with the Settings window's screen.

---

## Phase 6: User Story 4 - Find it from the menu bar (P3)

**Independent test**: quickstart 8.

- [X] T018 [US4] Create `Sources/DesktopNameManager/MainMenu.swift` (App, Edit and Window menus per contracts/app-ui.md), set once at launch; Window › Style and Preview opens the window for the frontmost window's display.

---

## Phase 7: Polish and cross-cutting

- [X] T019 [P] Update spec 014 `contracts/app-ui.md` (Editor opening, hotkey table, Dock and menu bar), `README.md`, `docs/app-and-cli.md`, `docs/release-notes/UNRELEASED.md` (FR-015).
- [X] T020 Run `just build`, `just test`, `just lint`, the dead-code gate (native build first); fix or record findings.
- [X] T021 *(2026-12-12: findings fixed in d642ae8; the 0.6.0 release review confirmed them.)* Independent review of the branch (subagent); resolve findings.
- [ ] T022 Live checks in quickstart.md with the maintainer; record results.

---

## Dependencies and execution order

Phase 2 blocks everything. US1 (T008–T011) before US2 (T012–T013), which uses the session. US3 and US4 depend on the
window existing (T009). Polish last. T002, T003 and T014 can be written in parallel.

## Implementation strategy

MVP: Phases 2 and 3 give a working window for one display. Add the menu (US2), then the Defaults path (US3) and the
Window menu (US4), each tested before the next.
