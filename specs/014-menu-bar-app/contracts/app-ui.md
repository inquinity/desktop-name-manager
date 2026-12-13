# Contract: the app's screens, windows and messages (spec 014)

What the person sees and can do. Layout and visual details are settled by the prototypes (FR-001, FR-002); this
contract fixes the content, the behavior and the wording rules the prototypes and the build must both follow. Text in
quotes is the proposed wording; the approved prototype may change wording, and `prototypes/REVIEW.md` records it.

## Menu-bar item (FR-010 to FR-012)

| Mode | The item |
|---|---|
| Icon and text (default) | icon + "dnm" (prototype review round 6) |
| Icon | icon |
| Hidden | no item |

The item never shows the Desktop's label (prototype review round 3, 2026-11-19): a label beside an icon reads as an
app's name. It does not change with Desktop switches. Its accessibility label is "Desktop Name Manager".

## Main window (FR-013, FR-013a, FR-016b)

A panel under the menu-bar item (an `NSPopover`, research R2), opened by clicking the item. In order; items in
brackets appear only when their condition holds.

1. The Desktop it is about (since 0.6.0, spec 019): three form rows, a secondary title right-aligned in a column and
   the value left-aligned beside it: "Display", "Label" (or "None") and "Format" (style, text color and size: the label's own, or the
   defaults; "Frosted, light text, large"). A value too long is cut with an ellipsis and shows in full as a tooltip
   (spec 019 Session 2026-12-13). (Before 0.6.0: the display's name, small, and the label in full, or "No label".)
2. The label field, placeholder "Label this Desktop", focused; it holds the current label, selected, or is empty. Beside
   it "Apply" (default, Return), off while the text is invalid or unchanged. One sentence under it when the text is
   too long (the editor's sentence); the field follows the editor's input rules. A Desktop with no label gets the
   shared defaults for new labels (Settings › Defaults since 0.6.0, spec 017), as `dnm set` with no options would; a
   labeled Desktop keeps its label's style and gets the new text. On success the main window closes.
3. separator, then (since 0.6.0, spec 019) [undo available] a row "Undo label change" or "Undo remove label" with an
   "Undo" button on the right, edged in faint red, with the seconds left beside it in small gray text ("42 s") (`checkUndo` passes; 60-second window; the row goes by itself a second before the store's 60 seconds end, so a press is never refused), then a row of buttons:
   [labeled] "Remove Label", and on the right "Style and Preview…", which closes
   the main window and opens the Style and Preview window for this display (spec 018), with any text typed in the
   field. (Before 0.6.0 these were menu-like rows, Undo read "Undo <Label|Remove> on <display>", and Style and Preview
   opened the editor in the same panel.)
4. separator
5. "Labels in use" with "<n> on <m> displays ›": opens the Labels pane.
6. One storage row: "Space used: <size>" and under it "<size> in old images", with "Clean Up…" (opens the Clean Up
   pane). When FR-016b holds, the second line is red, with a warning symbol ("⚠︎ 63.4 MB in old images"); there is no
   separate banner.
7. separator
8. "Settings…" ⌘, (opens the Settings window at General)
9. "Configuration…" (at Configuration)
10. "About Desktop Name Manager" (at About)
11. "Quit" ⌘Q

Two optional hotkeys (FR-014): the main hotkey opens this main window, the editor hotkey opens Style and Preview.
Each opens for the active display (`NSScreen.main`, else the screen under the pointer). The main window opens under
the item when it is shown on that display, else as a floating panel near the top of that display. Since 0.6.0
(spec 018) Style and Preview is a window of its own; the table is spec 018's (its contracts/app-ui.md):

| Press | Nothing open | Main window open | Style and Preview open |
|---|---|---|---|
| Main hotkey | main window, active display | moves to the next display | main window, active display (Style and Preview stays open) |
| Editor hotkey | Style and Preview, active display | Style and Preview for the main window's display; the main window closes | chooses the next display in its menu and comes forward; the window does not move |

"Next" is left to right by position, wrapping. With one display, or "Displays have separate Spaces" off, a main window
that would move stays and takes the keyboard, and the editor hotkey only brings Style and Preview forward. A moved
main window is about that display's Desktop: its label and Undo. A hotkey never hides a window.

The main window never lists other Desktops' labels (the Labels pane does). It opens on the display whose menu bar was
clicked and labels that display's Desktop on screen.

## Editor (FR-004 to FR-009)

Since 0.6.0 the editor is the Style and Preview window (spec 018 contracts/app-ui.md): an ordinary window on every
Space, with a menu choosing the display it labels, "Use as Defaults", and four ways in (the main window's "Style and
Preview…", the editor hotkey, Settings › Defaults and the Window menu). Cancel closes it. What follows describes its
contents; where spec 018 changed them (the header, the buttons, closing), the change is marked.

- Header: "Label this Desktop" and the display's name; since 0.6.0 a menu of the displays when there are two or more
  with separate Desktops, and under it "Replaces ‘<label>’." or a disconnected-display notice (spec 018).
- Label field: focused; holds the current label, selected, or is empty.
- Options start on the label's own for a labeled Desktop, else on the shared defaults (built in where none is chosen;
  spec 017). Apply sends every option as shown, so Automatic stays automatic whatever the defaults say.
- Preview: this Desktop's wallpaper with the label as it would be applied (research R6).
- Style: Automatic (with the choice it makes, for example "Automatic: frosted"), Plain, Halo, Frosted; each shown as a
  small render over this wallpaper.
- Color: Automatic, Light, Dark, Custom (a color well; stored as `#RRGGBB`).
- Position: the nine positions, as a three-by-three grid laid out as they sit on the screen (top-left, top, top-right;
  left, center, right; bottom-left, bottom, bottom-right; the middle row since 0.6.0, spec 016). Each cell is read by
  its name ("Top left", ..., "Center", ..., "Bottom right").
- Size: Small, Medium, Large.
- Buttons: [labeled] "Remove Label", "Use as Defaults" (since 0.6.0, spec 018), "Cancel", "Apply" (default, Return).
- Escape, Cancel and the close button close it with no change (no confirmation). Since 0.6.0 a click outside no
  longer closes it (spec 018 FR-004).

Color, position and size are always shown; there is no "More options" fold (prototype review round 9).

### Editor messages (FR-008, FR-009)

Input rules (prototype review round 3): line breaks and control characters (including tabs and text-direction marks)
typed or pasted are left out of the text, so they never need a message; Return applies; Shift-Return and Option-Return
do nothing; an empty field turns Apply off with no message. Applying asks for no confirmation; Undo is offered.

One sentence, under the field, shown instead of enabling Apply. The core's own sentences are used where they exist
(`LabelText`, `DnmError`), so the app and `dnm` say the same thing, except where the app's wording differs:

| Case | Message |
|---|---|
| Empty | none (Apply off) |
| Too long | "A label can have at most 30 characters; this one has N." |
| Unsupported wallpaper | One sentence naming the kind, with no reason clause and no "yet" (no Apply): "Dynamic wallpapers are not supported." Likewise "Shuffling wallpapers…", "Aerial wallpapers…" and "Apple catalog wallpapers are not supported." A file that is not a readable picture: "Cannot read wallpaper ‘<file name>’." No wallpaper file (a solid color, a full-screen app's Space, or a type with no file): "This Desktop has no wallpaper picture to label." The core has the same two sentences, followed by "Nothing was changed." (`DnmError.unreadableWallpaper`, `.noWallpaperFile`) |
| Original missing (Remove) | the core's `originalMissing` sentence |
| Store newer than the app | the core's `newerManifest` sentence, with "this app" for "this tool" and "Update the app." for "Update the tool." |
| A stamp from another store | the core's sentence, with "this app" for "this tool" and "then try again" for "then run again" |
| Any other failure | the core's sentence; the Desktop is left as it was |

A sentence from the core that names a `dnm` option or command is shown with the app's wording for the same action; the
list of such substitutions is part of the tasks and is tested.

## Welcome window (FR-017a)

Shown once: on the first launch for this user, never at a login start, and never again once dismissed. Content: the
app icon and name; what the app does in one sentence; how to start ("To label a Desktop, click <the item> in the menu
bar.", with the item drawn as it looks in the menu bar);
one button, "OK" (default, Return). Closing the window counts as OK. It holds no settings and no actions; Open at login
is in Settings only.

## Settings window (FR-015, FR-016, FR-016a, FR-019)

One window with a sidebar, as in System Settings: the sidebar lists the panes with an icon each, and the pane on the
right has its title at the top and its controls in grouped, rounded sections, a title on the left of each row and
its control or value on the right. No explanatory lines under rows, except the two promises in About.

Sidebar, in order (a gap between groups): General, Defaults, Clean Up; Configuration, Displays, Labels; About
(Defaults since 0.6.0, spec 017).

The main window's Settings… opens it at General, Configuration… at Configuration, About Desktop Name Manager at About,
"Labels in use" at Labels, and Clean Up… at Clean Up. Launching the app again while it runs opens it at General
(FR-017). It shows the Dock icon while open, and with it the app's menu bar (since 0.6.0: the app, Edit and Window
menus, spec 018).

- **General**:
  - System: "Open at login" (a switch, off by default); "Menu bar shows" (Icon and text / Icon / Nothing (hidden)).
    "Nothing (hidden)" is refused, with its sentence, until the main window's hotkey works, and that shortcut cannot
    be cleared while the item is hidden (FR-014a).
  - Hotkeys: "Open the main window" and "Open Style and Preview", each with a shortcut recorder, empty by default
    ("Record Shortcut"), with a clear button (×) once a shortcut is recorded; there is a hotkey exactly when its
    shortcut is recorded, so there is no on/off switch. A one-line error under a recorder when macOS refuses the
    shortcut: "Another app is using this shortcut. Choose another." (macOS does not report other apps' shortcuts, so
    this is rare); or when it is the other hotkey's: "This shortcut opens the main window. Choose another." / "This
    shortcut opens Style and Preview. Choose another."
  - (New Labels moved to its own pane, Defaults, in 0.6.0.)
- **Defaults** (spec 017, its contracts/app-ui.md): a note ("Used for new labels, in the app and by dnm. A label that
  gets new text keeps its own look."), Style, Color, Position (the editor's grid) and Size, and "Reset to built-in
  defaults". Each change is saved at once in the label store in use. No sample: the editor is where a label is seen
  before it is applied.
- **Clean Up**: the red message when FR-016b holds; Space: "Labeled images use" with the size, and "Older than N days"; "Old labeled images: <count>": the list with a checkbox each, their display,
  reason and size. A bar pinned under the list, which never scrolls away however long the list is: "Select all", the
  selection's count and size ("3 selected, 5.8 MB"; the whole list's, "22 images, 53.7 MB", when nothing is selected)
  and "Delete Selected…", off until something is selected; a confirmation sheet naming the count and size. With
  nothing old: "No old images." and no bar.
- **Configuration**: This Mac: macOS (version and chip), Separate Spaces (on or off, with a symbol), Displays (the
  count; opens Displays). Label defaults (since 0.6.0, spec 017): Style, Color, Position and Size, each with its value
  read-only, as `dnm check` reports them, with "Change…" opening Defaults. Storage: Labels in use (count and size; opens Labels), Old labeled images (size, with Clean
  Up…), Data folder (the path, shortened with `~`, with Show in Finder). Only what the app can read: no Accessibility
  row (the app does not use it) and no Space-shortcut row (macOS offers no public way to read it).
- **Displays**: one section per display, headed by its name ("Main display" under the main one) with an "Add
  Alias…" button; in it, one row per alias with a remove button (−), or "No aliases." Add Alias… opens a sheet (as
  Users & Groups' Add User…; decided 2026-11-21 after the inline field proved hard to find): "Add an Alias for
  <display>", a bordered field, the rules ("Letters, numbers, hyphens and underscores, up to 30. Not only digits."),
  Cancel and Add (default, Return; off while the field is empty). Adding and removing use the core's alias operations
  (`setAlias`, `removeAlias`), so the rules and sentences are `dnm alias`'s: not "main", not only digits ("An alias
  cannot be only digits.", without the core's `--display` clause), not a connected display's name. A refusal is one
  red line in the sheet, which stays open; an alias already on another display moves, and its new section says
  "<alias> moved here from <display>." A remove that fails shows one red line in that display's section. No confirmation: removing an alias is undone by
  adding it again.
- **Labels**: the labels in use, with their display and size, and their count and total under them.
- **About**: a header card with the app icon, "Desktop Name Manager", "Version 0.6.0 build 70" (a development build adds its commit, "Version 0.6.0 build 105 · 9e8c889", as `dnm --version` does; docs/RELEASING.md, Display), and the one-line
  tagline "Labels for your Desktops, right in the wallpaper." (no build date); Privacy: "Needs no permissions" and "Never connects", each with a check
  symbol and one line; Links: "GitHub ↗" (the source repository) and "Acknowledgements ›", which turns the pane to the
  acknowledgements with a back button. As in CodexBar: one row per third-party component shipped in the app bundle
  (transitive ones included), each with a disclosure arrow, its name, its authors, and its license identifier on the
  right (for example "Apache-2.0"); the arrow shows the full license text from the bundle's `Licenses/`, which
  scrolls. No links in the rows. No Updates section (the app
  never connects), no license line, no Copy button.

## Wording (FR-019a)

No window or message names the command-line tool, Terminal, or a `dnm` command or option. Where a core sentence
names one, the app shows its own wording for the same action (see Editor messages).

## Keyboard and VoiceOver (FR-027)

Every control reachable with Tab; Return applies; Escape cancels; the preview's accessibility value describes it; the
red message is text plus a symbol.
