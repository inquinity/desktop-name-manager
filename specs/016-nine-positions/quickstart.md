# Quickstart: validating nine label positions

Contracts: [contracts/cli.md](contracts/cli.md), [contracts/app-ui.md](contracts/app-ui.md). Model:
[data-model.md](data-model.md).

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

Expect all to pass, including the fixed-layout test for the six existing positions (research R6), which must also
have passed on the code before the change.

## 2. Local render checks (needs `wallpaper-samples/`)

```bash
just test --filter LegibilitySweep
```

```bash
just test --filter PreviewSnapshot
```

Expect every sample to pass for all nine positions (SC-003, SC-004).

## Live checks

Live checks change the real wallpaper (principle VII). Ask the maintainer first, then announce with
`say "Requesting lyve control"` and, when done, `say "Completed using lyve control"`.

### Before

```bash
cp "$HOME/Library/Application Support/com.apple.wallpaper/Store/Index.plist" "$TMPDIR/Index.plist.backup"
```

```bash
export DNM_STORE_DIR="$(mktemp -d)"
```

Use the `dnm` built from this branch (`build.noindex/debug/dnm`) and quote its `--version` in the record. The current
Desktop must show a still wallpaper.

### Scenarios

3. **Command line, middle row.** Run `dnm set Mail --position left`, then `center`, then `right`. Each time, the
   label is halfway between where `bottom-left` and `top-left` would put it (with the Dock at the bottom, slightly
   above the screen's true middle), against the left side, in the middle, or against the right side, with matching
   text alignment; the confirmation line names the position.
4. **Report and remove.** After `center`: `dnm show` prints `position:   center`, `dnm show --json` has
   `"position": "center"`. `dnm remove` restores the original wallpaper exactly. Repeat the removal check after
   `left` and `right`.
5. **Errors and completions.** `dnm set Mail --position middle; echo $?` prints the nine values in grid order and
   exits 2, with the wallpaper unchanged. `dnm set Mail --position CENTER` works. In zsh and bash,
   `dnm set Mail --position <Tab>` offers nine values.
6. **Downgrade gap (research R5).** With a label at `center` in the throwaway store, run the installed 0.5.x `dnm list`
   against the same `DNM_STORE_DIR`: it refuses with the "damaged" message and changes nothing. With this branch's
   `dnm`, run `dnm remove` (the wallpaper is restored), then delete the `DNM_STORE_DIR` folder's contents; the installed
   0.5.x `dnm list` then works on the empty store. This is the release note's way back.
7. **App.** Open the development app with the throwaway store (`just run-app`, with `DNM_STORE_DIR` set).
   In Style and Preview, the position grid has three rows; choosing each middle-row cell moves the preview and the
   style chips' renders; Apply matches the preview. With VoiceOver on, the cells read "Left", "Center", "Right" and
   the selected one is announced as selected. In Settings › General › New Labels, Position lists nine names in grid
   order; set it to Center and label from the main window: the label is centred.
8. **Existing positions.** Label once at `top` and once at `bottom-right` with this build and compare with the same
   label made by the installed 0.5.x (screenshots): same place.

### After

Remove every label set (`dnm remove`), and remove the throwaway store. Restore `Index.plist` from the backup only if
the wallpapers are not as they were.

## Record

Date, macOS version, `dnm --version`, and the outcome of each scenario, in this file under a "Results" heading.

## Results

_(not run yet)_
