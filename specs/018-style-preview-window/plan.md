# Implementation Plan: Style and Preview in its own window

**Branch**: `018-style-preview-window` | **Date**: 2026-12-12 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/018-style-preview-window/spec.md`

## Summary

Style and Preview moves out of the panel under the menu-bar item into one ordinary window that shows on every Space.
Technically:
- a window controller of its own beside Settings; the panel keeps only the main window (research R1);
- the window joins all Spaces and re-reads the chosen display's Desktop after a Space switch (R2);
- one `EditorDraft` whose display can change, keeping the edits; Apply and Remove take the display at press time (R3);
- a display menu, alias first, left to right, with a fallback when a display goes away (R4);
- four ways in through one entry point; the editor hotkey steps the menu while the window is open (R5);
- a real main menu with App, Edit and Window menus, the Window menu holding "Style and Preview" (R6);
- the window's place remembered in the app's preferences (R7);
- "Use as Defaults" writing spec 017's four defaults in one transaction (R8).

## Technical Context

**Language/Version**: Swift 6.4 (language mode 6), as the package.

**Primary Dependencies**: unchanged: AppKit, SwiftUI, CoreGraphics, ImageIO; swift-argument-parser for `dnm`. No new
dependency.

**Storage**: none new in the label store. The window's frame is kept in the app's own preferences under an autosave
name (R7). "Use as Defaults" writes spec 017's existing `defaults` field.

**Testing**: Swift Testing through `just test`: app-model tests for the draft, the display list and "Use as Defaults"
on a temporary store with the fake wallpaper system (R9); window, menu bar and Space behavior checked live
(quickstart.md).

**Target Platform**: macOS 27 or later, Apple silicon (unchanged).

**Project Type**: macOS menu-bar app and CLI sharing one core library (SwiftPM). `dnm` does not change.

**Performance Goals**: switching displays shows the new preview as fast as opening the editor does today; a Space
switch that leaves the chosen display's wallpaper unchanged renders nothing.

**Constraints**: public interfaces only (Space change notification, collection behavior, screen parameters); no
permission; Apply never labels a display other than the one named (SC-005).

**Scale/Scope**: the app target (`AppDelegate`, `PopoverPresenter`, a new `EditorWindowController`, a new main-menu
builder, `Windows.swift`), the app library (`EditorDraft`, `EditorView`, `DefaultsPane`, `LabelDefaultsModel`,
`SettingsModel`, a display-list model), their tests, the README, spec 014's `contracts/app-ui.md`,
`docs/app-and-cli.md` and the release notes.

**Minimum macOS**: 27, unchanged. Every interface used is available far earlier.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Check | Result |
|---|---|---|
| I. Public APIs only | `NSWindow.collectionBehavior`, `NSWorkspace.activeSpaceDidChangeNotification`, `NSApplication.didChangeScreenParametersNotification`, `NSScreen.localizedName`, `NSApp.mainMenu`/`windowsMenu`, frame autosave; no Space identifiers or system files | Pass |
| II. Never require SIP changes | Nothing touches SIP | Pass |
| III. Least permission | A window on all Spaces needs no permission; nothing switches Spaces | Pass |
| IV. Local-only | No network or telemetry | Pass |
| V. Reversible changes | Labels are applied, removed and undone through the same operations; "Use as Defaults" changes no wallpaper | Pass |
| VI. Distributable via Homebrew | No packaging change | Pass |
| VII. Tested | Model tests (R9); live checks in quickstart.md with the Index.plist backup | Pass |
| VIII. Public-repo hygiene | Synthetic displays and aliases in tests; the two-identical-displays check records the naming pattern, not real names | Pass |

App Store goal: every interface is allowed in a sandboxed app. Pass.

Re-checked after Phase 1 design: unchanged, all pass. No complexity tracking needed.

## Project Structure

### Documentation (this feature)

```text
specs/018-style-preview-window/
├── spec.md
├── plan.md              # this file
├── research.md          # R1–R9
├── data-model.md
├── quickstart.md        # live checks
├── contracts/
│   └── app-ui.md        # the window, the menu bar, the hotkey change
└── checklists/
    └── requirements.md
```

### Source Code (repository root)

```text
Sources/DesktopNameManager/          # the app target (AppKit glue)
├── AppDelegate.swift                # owns the editor window controller; sets the main menu
├── EditorWindowController.swift     # new: the one window (R1, R2, R5, R7)
├── MainMenu.swift                   # new: App, Edit and Window menus (R6)
├── PopoverPresenter.swift           # loses the editor page; "Style and Preview…" hands over
├── ActiveDisplay.swift              # next display for the hotkey, screen of a window
└── Windows.swift                    # DockPresence counts the editor window

Sources/DesktopNameApp/              # the app library (testable)
├── Model/EditorDraft.swift          # switchDisplay, reload; actions take the display (R3)
├── Model/EditorDisplays.swift       # new: menu entries, order, next, fallback (R4)
├── Model/LabelDefaultsModel.swift   # setAll, matches (R8)
├── Editor/EditorView.swift          # display menu header, "Replaces" line, Use as Defaults
├── Windows/DefaultsPane.swift       # "Open Style and Preview…"
└── Windows/SettingsModel.swift      # the action closure for that button

Tests/DesktopNameAppTests/
├── EditorDraftTests.swift           # display switch and reload keep edits; Apply targets
├── EditorDisplaysTests.swift        # new
└── LabelDefaultsModelTests.swift    # setAll, matches
```

**Structure Decision**: the existing split. Decisions live in the app library where they can be tested with the fake
wallpaper system; windows, menus and notifications stay in the app target.

## Complexity Tracking

None.
