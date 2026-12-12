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

### 2026-12-12, macOS 27.2.1, `dnm` 0.5.1 build 71 · 7211cde (this branch), installed `dnm` 0.5.0 build 68

One display (built-in). Throwaway stores; `Index.plist` backed up first; the original wallpaper restored with
`dnm remove` after every step and confirmed at the end (`Index.plist` itself was not restored: not needed).

| Scenario | Result |
|---|---|
| 1. Automated checks | Pass: build, 569 tests, dead-code. `just lint` fails on five SC2337 warnings in `scripts/release.sh`, which predate this branch. |
| 2. Local render checks | Pass, with the accepted limitation (sample 2 at `right`, 93.6%; spec 016, Known limitations). |
| 3. Middle row from the command line | Pass. In the labeled images `dnm` set, `left`, `center` and `right` sit halfway between the menu bar and the Dock (just above the screen's middle, with the bottom Dock), against the left side, in the middle and against the right side; Automatic chose Plain, Plain and Frosted. |
| 4. Report and remove | Pass. `dnm show` and `show --json` give `left`, `center`, `right`; each `dnm remove` restored the original wallpaper (same file). |
| 5. Errors and completions | Pass. `--position middle` exits 2 with the nine values in grid order and changes nothing; `CENTER` works. The generated zsh and bash scripts offer the nine values in grid order; Tab was not pressed in a live shell. |
| 6. Downgrade gap | Confirmed research R5. 0.5.0 reports "The stored data is damaged and was left alone" for a store with a `center` label and leaves it byte-identical. After `dnm remove` alone it still refuses; after the store is emptied it works. The release note's fresh start is right. |
| 7. App | Pass for the controls: Settings › New Labels › Position lists the nine names in grid order and saves Center; Style and Preview shows a three-by-three grid, opens on the default (Center), and the preview moves to `right`, `left` and `center` as chosen (Automatic says Frosted at `right`, Plain at `left` and `center`, as the command line chose). Apply stored the label at `center` (`dnm show`). VoiceOver was not run; the cell names are covered by the app tests. See the finding below. |
| 8. Existing positions | Pass. Labels at `top` and `bottom-right` made by this build and by 0.5.0 are pixel-identical. |

**Finding (not caused by this branch):** with a throwaway store, the Desktop showed black after a label was set,
both from this build and from the released 0.5.0, at old and new positions alike, with the store in the session
scratch folder or in `$TMPDIR`. macOS reported the labeled file as the wallpaper and the file was intact (the images
above were read from it). Removing the label brought the wallpaper back each time. The same check with the real store
(0.5.0, `dnm set` without `DNM_STORE_DIR`) drew the labeled wallpaper normally, so everyday use is not affected. Only
the on-screen look of throwaway-store runs is: judge placement from the labeled image itself, as above, or use the
real store with the backup and `dnm remove` rules.
