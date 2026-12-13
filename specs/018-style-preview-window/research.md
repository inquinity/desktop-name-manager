# Research: Style and Preview in its own window

**Feature**: spec 018 | **Date**: 2026-12-12

Every interface named here is public AppKit or Foundation. None reads a system file or preference (constitution I).

## R1. One window, separate from the panel

**Decision**: Style and Preview leaves the panel under the menu-bar item (`PopoverPresenter`, `PanelContent.editor`) for
a window controller of its own in the app target, `EditorWindowController`, beside `SettingsWindowController`. It is an
ordinary titled window (`.titled, .closable, .miniaturizable, .fullSizeContentView`), never released while the app runs,
and holds at most one `EditorDraft`. The panel keeps only the main window; its editor page, the "Cancel goes back to the
main window" path and `editorClosesWindow` are removed.

**Rationale**: an `NSPopover` closes when it loses the keyboard and is pinned to the item, and the floating panel is
`.nonactivatingPanel` at `.floating` level and closes when the app resigns (spec FR-001, FR-004). The Settings window
already shows how an ordinary window is kept and shown; reusing the pattern keeps one way of doing it.

**Alternatives considered**: keeping the floating panel and only dropping its close-on-resign (still a floating panel,
not an ordinary window; no title bar, so no close button); a SwiftUI `Window` scene (the app has no SwiftUI `App`; it is
wired in `AppDelegate`, and mixing would split window management in two).

## R2. The window on every Space, following the chosen display's Desktop

**Decision**: the window sets `collectionBehavior` to include `.canJoinAllSpaces` (and `.fullScreenAuxiliary`, so it
can sit over a full-screen app's Space while it is in front). The controller observes
`NSWorkspace.activeSpaceDidChangeNotification`. On a change it asks the draft to reload the chosen display's
preview origin and current label, keeping the text and options, and reads again at 0.5, 1, 1.5 and 2 s, because macOS
reports a new Desktop's wallpaper up to about 1.6 s after a switch (spec 014 spike S1, research R5; the main window
already does this in `rereadAfterSwitch`). A reload that finds the same wallpaper and label changes nothing on screen.

**Rationale**: the spec requires the preview and Apply never to disagree (FR-016, SC-005). The notification is public
and does not say which display changed, so reading the chosen display's wallpaper again is the only test, and it is
cheap when nothing changed (the origin's file URL is compared before rendering).

**Alternatives considered**: tracking Space identifiers (not public); applying to the Desktop captured at opening
(would label a Desktop no longer on screen, which `setDesktopImageURL` cannot do anyway).

## R3. Switching displays inside one draft

**Decision**: `EditorDraft` gains `switchDisplay(to:currentLabel:)` and `reload(currentLabel:)`, both of which keep
`text`, `style`, `color`, `position` and `size`, set the new display or label, and load the new preview origin through
the same `load` path (state `loading` until the picture arrives). The `EditorActions` closures take the display as an
argument (`apply(display, text, options)`, `remove(display)`) so Apply and Remove act on the display chosen at the time
they are pressed. A label to replace is shown as "Replaces ‘<label>’." under the header when the chosen display has one.

**Rationale**: FR-008 keeps the edits across a display change; FR-016 the same across a Space change. One draft with a
mutable display keeps Apply's target in one place. Passing the display into the action makes SC-005 testable in the
model tests with the fake wallpaper system.

**Alternatives considered**: a new draft per display that copies the edits (two objects to keep in step, and the
render generation counter would restart).

## R4. The display menu

**Decision**: the header shows a `Picker` (menu style) of the displays from `WallpaperSystem.displays()`, ordered left
to right by frame (`ScreenOrder`), when there are two or more and `NSScreen.screensHaveSeparateSpaces` is true;
otherwise the target display's name as text (`MenuBarState.targetDisplay`, unchanged). Each entry is the display's
first active alias (`DisplayResolver.activeAliases`, store order), else `Display.name` (`NSScreen.localizedName`,
already sanitized). The list is rebuilt on `NSApplication.didChangeScreenParametersNotification`; when the chosen
display is gone, the draft switches to the display under the window (`window.screen`, else the main display) and the
header shows "<name> was disconnected." until the person changes something.

**Rationale**: FR-006, FR-007, FR-009, and the corrected separate-Spaces case. Aliases are read from the store the same
way the Displays pane does. How macOS names two identical displays is not documented; quickstart scenario 6 records it.

**Alternatives considered**: showing every alias joined (long; the Displays pane already lists them); listing displays
by `NSScreen.screens` order (not left to right, and it changes with the main display).

## R5. Ways in

**Decision**: one entry point, `EditorWindowController.show(for: NSScreen?)`, resolved to a display with
`ActiveDisplay.display(for:system:)`:
- the main window's "Style and Preview…" closes the panel and calls it with the panel's display's screen;
- the editor hotkey calls it with `ActiveDisplay.forHotkey()` when the window is closed; when it is open, it steps the
  draft to the next display with `ScreenOrder` (none when Spaces span the displays) and brings the window forward
  without moving it (FR-011);
- Settings › Defaults gets "Open Style and Preview…", calling it with the Settings window's screen; the pane receives
  it as an action closure from `SettingsModel`, as it receives its other actions, so the app library stays free of the
  window controller;
- a Window menu item calls it with `NSApp.keyWindow?.screen`, else the hotkey's screen.
When the window is open and a way in names a display, the draft switches to it (R3) and the window comes forward.

**Rationale**: FR-002, FR-010, FR-011. `HotkeyKind.editor` stops going through `PopoverPresenter.hotkey`; the main
hotkey's table loses its "Editor open" column (contracts/app-ui.md).

## R6. The app's menu bar

**Decision**: the app sets `NSApp.mainMenu` once at launch with: the app menu (About Desktop Name Manager, which
opens Settings at About; Settings… ⌘,; Hide ⌘H; Hide Others; Show All; Quit ⌘Q), the standard Edit menu (Undo, Redo,
Cut, Copy, Paste, Select All, sent to the first responder), and a Window menu (Minimize ⌘M, Zoom, a separator, "Style
and Preview", a separator, Bring All to Front) registered as `NSApp.windowsMenu`. The menu bar shows only while the app
is a regular app, which `DockPresence` already arranges; the editor window counts as one of its windows (FR-012).
"Style and Preview" has no key equivalent: the editor hotkey is global and may be anything.

**Rationale**: today the app sets no main menu, so with Settings open its menu bar holds only the app's name, and text
fields depend on the panel's own key handling for copy and paste. A standard Edit menu is what makes ⌘C, ⌘V and ⌘A work
in an ordinary window's text field. The Window menu is where FR-012 asks for the entry, and registering it as
`windowsMenu` lets macOS add the open windows to it.

**Alternatives considered**: only a Window menu (leaves editing keys to chance in the new window).

## R7. Remembering the window's place

**Decision**: the window's top-left corner is kept in the app's own preferences (`styleAndPreviewTopLeft`) when it
closes. *(Changed in implementation from a frame autosave name: the window's height follows its content, so only the
corner is worth keeping, and the top edge is held in place while the content grows or shrinks.)* On show, if the saved
corner is not on a connected screen's visible frame, the window is placed near the top centre of the screen it is
opened for, as the floating panel was. The display chosen is never remembered (spec Assumptions).

**Rationale**: FR-005. The app's own preferences are the right place for window state; label data stays in the store.

## R8. "Use as Defaults"

**Decision**: a button in the editor's button row, left of Cancel, calling `LabelDefaultsModel.setAll(_:)`, a new
method that writes the four values in one `Store.setLabelDefaults` transaction (spec 017's single save). Style
Automatic is saved as `.automatic`; Color Automatic as `.automatic`. The button is disabled while
`DefaultsInEffect(stored)` equals the window's four values. On success the window shows "Saved as defaults." under
the buttons for 3 seconds; a failure shows the core's sentence there. The window uses the same `LabelDefaultsModel`
instance as the Settings window's Defaults pane (owned by `SettingsModel`), so an open pane shows the new values at
once; the pane also reloads whenever a window becomes key (spec 017) (FR-013).

**Rationale**: one transaction keeps `dnm check` from ever seeing half the change; reusing `DefaultsInEffect` for the
comparison uses the same spelling as check and Configuration.

## R9. Testing

**Decision**:
- `EditorDraftTests` (app tests, fake wallpaper system): switching display keeps the edits and loads the other
  wallpaper; `reload` after a Space change keeps the edits and follows the new label; Apply and Remove act on the
  display chosen at the time; the "Replaces" line follows the label.
- `LabelDefaultsModelTests`: `setAll` writes one transaction; "Use as Defaults" is off when the values match.
- `EditorDisplayListTests`: menu or text by display count and separate Spaces; alias before name; left-to-right order;
  the next display wraps; the fallback when the chosen display goes away.
- Window, menu bar and Space behavior are AppKit glue in the app target, checked live (quickstart.md).

**Rationale**: the same split as specs 014 and 017: decisions in testable models, glue checked by hand.
