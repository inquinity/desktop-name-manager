# Tasks: A visible way into Style and Preview, and back to the main window

**Input**: [spec.md](spec.md), [plan.md](plan.md), [quickstart.md](quickstart.md)

## Phase 1: User Story 1 - See how my label will look, and change it (P1)

- [X] T001 [P] [US1] `Tests/DesktopNameAppTests/MainWindowLookTests.swift`: the format line (style, color, size) for built-in defaults, chosen defaults, a labeled Desktop (custom color), a change of defaults; the carried text only when it differs and is not blank.
- [X] T002 [P] [US1] `EditorSessionTests.textFromTheMainWindowStartsAFreshDraftButNotAnOpenOne`.
- [X] T003 [US1] `lookLine`, `newLabelOptions` and `textForStyleAndPreview` in `Sources/DesktopNameApp/Main/MainWindowModel.swift`.
- [X] T004 [US1] The look row in `Sources/DesktopNameApp/Main/MainView.swift`; the menu row removed.
- [X] T005 [US1] Pass the text through `PopoverPresenter`, `AppDelegate`, `EditorWindowController.show(for:text:)` and `EditorSession.open(for:text:)`.

## Phase 2: User Story 2 - Move between Settings and Style and Preview (P2)

- [X] T006 [US2] ~~"Main Window" in `Sources/DesktopNameManager/MainMenu.swift`; `PopoverPresenter.showFromWindowMenu(screen:itemButton:)`.~~
  Replaced 2026-12-13: "Style and Preview…" and "Settings…" in `MainMenu.swift`; "Switch to Style and Preview…" in the Defaults pane closes Settings (`AppDelegate.swift`, `DefaultsPane.swift`).

## Phase 3: Polish

- [X] T007 README, spec 014 `contracts/app-ui.md` (Main window item 3), spec 018 `contracts/app-ui.md` (Window menu), release notes.
- [X] T008 `just test`, `just lint`, the dead-code gate.
- [ ] T009 Live checks in quickstart.md with the maintainer.
