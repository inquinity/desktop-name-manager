# Contract: Style and Preview window (spec 018)

Changes to spec 014 [contracts/app-ui.md](../../014-menu-bar-app/contracts/app-ui.md). Everything not named here is
unchanged: the editor's contents, messages and input rules (Editor, Editor messages), the main window, Settings.

## The window

- One ordinary window titled "Style and Preview", with close and minimize buttons; on every Space; not floating.
- Opens where it was last closed if that place is on a connected display; else near the top centre of the display it
  is opened for.
- Clicking elsewhere leaves it open. Apply (Return) applies and closes. Cancel, Escape and the close button close with
  no change and no confirmation. Cancel never reopens the main window.
- While it is open the app shows its Dock icon and menu bar, as for Settings.

### Header

| Displays | Separate Spaces | Header |
|---|---|---|
| one | either | "Label this Desktop" and the display's name, as text |
| two or more | off | "Label this Desktop" and the main display's name, as text |
| two or more | on | "Label this Desktop" and a pop-up menu of the displays, left to right |

Each display is shown by its first alias, else its name as macOS shows it. Below the header, when the chosen display
has a label: "Replaces ‘<label>’." When the chosen display was disconnected: "<name> was disconnected." until the next
edit.

Choosing another display, or a Space switch on the chosen one, keeps the text and every option once anything was
edited; with nothing edited (everything still equals what the window started with for its Desktop) it shows that
Desktop's own label and look instead (spec Session 2026-12-13). Either way it shows `loading` until that Desktop's
wallpaper is read, then previews it.

### Buttons

[labeled] "Remove Label" · "Use as Defaults" · "Cancel" · "Apply" (default).

"Use as Defaults" saves style, color, position and size (not the text) as the label defaults; off while they equal
the defaults in effect; afterwards "Saved as defaults." shows under the buttons for 3 seconds.

## Ways in

| From | Display |
|---|---|
| Main window, "Style and Preview…" (the main window closes) | the main window's display |
| Editor hotkey, window closed | the active display |
| Settings › Defaults, "Switch to Style and Preview…" (left of Reset; Settings closes, spec 019) | the display the Settings window is on |
| Window › Style and Preview… (closes nothing, spec 019) | the display of the frontmost window |

With the window open, each brings it forward and, if it names a display, chooses it, keeping the edits.

## Hotkeys (replaces the table in spec 014)

| Press | Nothing open | Main window open | Style and Preview open |
|---|---|---|---|
| Main hotkey | main window, active display | moves to the next display | main window, active display (Style and Preview stays open) |
| Editor hotkey | Style and Preview, active display | Style and Preview for the main window's display; the main window closes | chooses the next display in its menu and comes forward; the window does not move |

With one display, or separate Spaces off, the editor hotkey only brings the window forward.

## Menu bar (shown while the app has a window open)

- **Desktop Name Manager**: About Desktop Name Manager (Settings at About) · Settings… ⌘, · Hide ⌘H · Hide Others ⌥⌘H ·
  Show All · Quit ⌘Q
- **Edit**: Undo ⌘Z · Redo ⇧⌘Z · Cut ⌘X · Copy ⌘C · Paste ⌘V · Select All ⌘A
- **Window**: Close ⌘W · Minimize ⌘M · Zoom · Style and Preview… · Settings… (spec 019) · Bring All to Front, and the
  other open windows (added by macOS; Style and Preview and Settings are not listed twice). The menu-bar panel is not
  in this menu: the item and the hotkeys open it.
