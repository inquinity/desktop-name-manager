# Quickstart: validating the Style and Preview window

Contract: [contracts/app-ui.md](contracts/app-ui.md). Model: [data-model.md](data-model.md).

## 1. Automated checks (no wallpaper change)

```bash
just build
```

```bash
just test
```

```bash
just lint
```

```bash
just dead-code
```

Expect all to pass (run the native build first when `just dead-code` runs on its own).

## Live checks

Live checks change the real wallpaper (principle VII). Ask the maintainer first, then announce with
`say "Requesting lyve control"` and, when done, `say "Completed using lyve control"`. The computer-use tools cannot
reach a development build, so the maintainer drives the app; `dnm show` reads the result.

### Before

```bash
cp "$HOME/Library/Application Support/com.apple.wallpaper/Store/Index.plist" "$TMPDIR/Index.plist.backup"
```

```bash
export DNM_STORE_DIR="$(mktemp -d)"
```

Start the development app with that store. Each Desktop used shows a still wallpaper and has no label. Scenarios 3, 5
and 6 need two displays.

### Scenarios

1. **An ordinary window.** From the main window choose "Style and Preview…": the main window closes and the window
   opens with a title bar. Type "Mail", pick Halo; click another app's window, then the Style and Preview window: the
   edits are there. Drag it elsewhere; Apply: `dnm show` reports "Mail", halo.
2. **Closing.** Open it, edit, press the close button: nothing changed (`dnm show`). Open it again: it opens where it
   was left, with fresh values.
3. **The display menu.** Open it on display A; type "Mail", pick `top`. Drag the window onto B: the menu still names
   A. Choose B in the menu: the preview shows B's wallpaper with "Mail" at `top`; Apply labels B (`dnm show` for B)
   and A is unchanged.
4. **Following a Space switch.** Open it on a Desktop, type "Mail"; switch to another Desktop on the same display
   (Control-arrow): the window is there, the edits kept, the preview shows the new Desktop's wallpaper within about two
   seconds. Apply labels the Desktop on screen, not the first one. Remove the label; switch back.
5. **Disconnecting.** Open it for the external display B and disconnect B: the window switches to the display it is
   on and says "<B> was disconnected."; the edits are kept.
6. **Display names.** Give B an alias in Settings › Displays: the menu shows the alias. Record, without real names
   (principle VIII), how macOS names two identical displays, if available.
7. **From Settings and back.** In Settings › Defaults press "Switch to Style and Preview…": it opens for the display
   Settings is on and Settings closes. Pick Frosted, Dark, `center`, Large and press "Use as Defaults": "Saved as defaults." shows, the
   button turns off, the Defaults pane shows the four, `dnm check` lists them, and no label changed.
8. **Window menu.** Reopen Settings; Window › Style and Preview… brings the window forward (or opens it). In its
   text field, ⌘A, ⌘C and ⌘V work.
9. **Hotkey.** Set the editor hotkey. Window closed: it opens for the active display. Window open, two displays: each
   press steps the menu to the next display; the window does not move.

### After

Remove the label from each display used, naming them (`dnm displays` lists them), for example:

```bash
build.noindex/debug/dnm remove main
```

Restore `Index.plist` from the backup only if a wallpaper is not as before. Remove the throwaway store.

## Results

2026-12-13, `0.6.0 build 105 · 9e8c889` (development build, its own data folder), a built-in and one external
display, Desktops separate. The maintainer drove the app; `dnm list` and `dnm show` read the results.

- Scenarios 1 to 9: pass (maintainer). Two identical displays were not available, so how macOS names them is still
  unrecorded (scenario 6).
- Fixed during the checks, each committed on its own: a wallpaper made by another data folder showed "This could not
  be done" with an endless spinner (`0e90b61`); the field now follows the display while browsing (`b48b61f`); the
  Window menu and "Switch to Style and Preview…" (spec 019, `8d6910c`, `78d8aec`, `9e8c889`).
- Restoring afterwards: one `dnm remove` reached the Desktop next to the labeled one, after a Desktop switch, so the
  label stayed on the other Desktop; removing it again from that Desktop restored it. Both Desktops had the same
  picture, so nothing was lost. Why `dnm remove` took the other Desktop is not known. A reproduction the same day
  (two Desktops with different pictures; label one, switch to the other, once directly and once after quick switches
  back and forth; `dnm show` at once and for 45 seconds after) read correctly every time, and the removal touched only
  the labeled Desktop. Not reproduced; watch for it.
