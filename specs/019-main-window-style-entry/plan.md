# Implementation Plan: A visible way into Style and Preview, and back to the main window

**Branch**: `019-main-window-style-entry` | **Date**: 2026-12-12 | **Spec**: [spec.md](spec.md)

## Summary

The main window gets a line under its field that says how the label will look, with "Style and Preview…" beside it;
typed text carries into Style and Preview; the Window menu gets "Main Window". Small: three model members, one view
row, one menu item. *(Changed 2026-12-13, during the live checks: three form rows above the field, a button row and an
Undo row under it, and a Window menu with "Style and Preview…" and "Settings…" instead of "Main Window"; see the
spec's Session 2026-12-13.)*

## Technical Context

**Language/Version**: Swift 6.4. **Dependencies**: unchanged. **Storage**: none new. **Testing**: Swift Testing app
tests on the fake wallpaper system (`MainWindowLookTests`, `EditorSessionTests`); the menu item live
(quickstart.md). **Target**: macOS 27, Apple silicon. **Minimum macOS**: unchanged.

## Design

- `MainWindowModel.lookLine`: the label's own look (automatic choices read "Automatic style" and "automatic text
  color"), else `controller.newLabelOptions()`, re-read on every store change so a change in Settings › Defaults
  shows at once. Positions use the editor's names, lowercased.
- `MainWindowModel.textForStyleAndPreview`: the field's text when it is not blank and differs from the label's.
  `PopoverPresenter` passes it with the display; `EditorSession.open(for:text:)` sets it on a fresh draft only.
- `MainView`: the "Style and Preview…" menu row goes; a row under the field holds the look line and a small button.
  *(Changed 2026-12-13: three form rows above the field (`InfoRow`), and a button row under it with
  Remove Label, Undo and Style and Preview.)*
- `MainMenu`: "Main Window" above "Style and Preview", calling `PopoverPresenter.showFromWindowMenu`, which closes an
  open main window and opens it for the frontmost window's screen, under the item when the item is shown on that
  screen, else as the floating panel, exactly as the main hotkey does. *(Changed 2026-12-13: the Window menu has
  "Style and Preview…" and "Settings…" instead, `showFromWindowMenu` is gone, and only Settings › Defaults' "Switch to
  Style and Preview…" closes Settings; the Settings window is left out of the automatic window list.)*

## Constitution Check

| Principle | Result |
|---|---|
| I. Public APIs only | Pass: SwiftUI and `NSMenu` only |
| II. SIP | Pass |
| III. Least permission | Pass: none |
| IV. Local-only | Pass |
| V. Reversible | Pass: labels change only through Apply, as before |
| VI. Homebrew | Pass |
| VII. Tested | Pass: model tests; live check of the menu item in quickstart.md |
| VIII. Public-repo hygiene | Pass |

Re-checked after design: unchanged.

## Complexity Tracking

None.
