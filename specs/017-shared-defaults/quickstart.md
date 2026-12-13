# Quickstart: validating shared label defaults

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

Expect all to pass. With no defaults in the store, every existing `set` test passes unchanged (SC-003).

## Live checks

Live checks change the real wallpaper (principle VII). Ask the maintainer first, then announce with
`say "Requesting lyve control"` and, when done, `say "Completed using lyve control"`.

With a throwaway store the Desktop may show black after labeling (spec 016 quickstart, Finding); judge what a label
looks like from its image (`dnm show` names the file) and use `dnm show` for its options.

No scenario uses the real store of the installed release: development builds keep their own data folder (ending in
`.dev`) and never read it. The carry-over of 0.5.x preferences into the real store (research R6) is covered by the app tests
and checked once when 0.6.0 is installed on this Mac (scenario 8).

### Before

```bash
cp "$HOME/Library/Application Support/com.apple.wallpaper/Store/Index.plist" "$TMPDIR/Index.plist.backup"
```

```bash
export DNM_STORE_DIR="$(mktemp -d)"
```

Use the `dnm` built from this branch (`build.noindex/debug/dnm`) and quote its `--version` in the record. The current
Desktop must show a still wallpaper and have no label.

### Scenarios

1. **No defaults, as before.** `dnm set Mail` → the confirmation line and `dnm show` give the built-in options
   (automatic style and color, `bottom-left`, `medium`). `dnm check` lists the four as built in. `dnm remove`.
2. **Defaults pane.** Open the development app on the same store (`just run-app` with `DNM_STORE_DIR` set). Settings
   has Defaults directly after General, and General has no New Labels section. Choose Frosted, Light, Center, Large.
   `dnm check` lists the four as chosen in the app; `dnm check --json` has the `defaults` object with `source` `app`.
   Configuration shows the same.
3. **Same label from both.** Label the Desktop "Mail" from the main window's field; note `dnm show`; `dnm remove`.
   Run `dnm set Mail`; `dnm show` reports the same options and the same image file name (reused, spec 009). Then
   `dnm set Mail --size small`: small, the rest the defaults. Then `dnm set Mail --style automatic`: the style is chosen
   from the wallpaper. `dnm remove`.
4. **Relabel keeps the look.** `dnm set Mail --style halo --position top`; `dnm set Email`; `dnm show` reports halo at
   `top`. In the app, type "Inbox" in the main window's field: still halo at `top`. Open Style and Preview on that
   Desktop: it shows halo at `top`. `dnm remove`.
5. **Reset.** In Settings › Defaults, Reset to built-in defaults: the controls show Automatic, Automatic, Bottom left,
   Medium, the button turns off, `dnm check` lists all four as built in, and no label changed. Open Style and Preview
   on an unlabeled Desktop: it starts on the built-in choices.
6. **0.5.0 refuses format 4.** After scenario 2 the throwaway store is format 4. Run the installed 0.5.0
   `dnm list` with the same `DNM_STORE_DIR`: it exits 1 with "The stored data is format 4, newer than this tool
   understands (3). Update the tool. Nothing was changed." and the store is byte-identical afterwards.
7. **Throwaway store untouched.** With `DNM_STORE_DIR` set to a new empty folder and the `defaultSize` preference set,
   start the development app: Settings › Defaults shows every choice built in and the preference is still there.
   Remove the preference afterwards.
8. **At the 0.6.0 install (after the release, real store).** Before upgrading, note the 0.5.x app's New Labels
   choices. After installing 0.6.0 and starting the app once: Settings › Defaults shows the same choices, `dnm check`
   reports them as chosen in the app, and `defaults read com.altmansoftwaredesign.desktop-name-manager defaultPosition`
   fails (the key was moved). Record the result with the release's gate record.

### After

Remove every label set (`dnm remove`), quit the development app, unset `DNM_STORE_DIR`, and remove the throwaway
stores. Restore `Index.plist` from the backup only if the wallpapers are not as they were. Restart the development app
normally if it was running before.

## Record

Date, macOS version, `dnm --version`, and the outcome of each scenario, in this file under a "Results" heading.

## Results

2026-12-12, macOS 27.2.1, `dnm --version` `0.6.0 build 83 · 8fc46e9` (the dev app from the same commit). Throwaway
stores in the session scratchpad; `Index.plist` backed up first and not needed: `dnm remove` restored the wallpaper.
The computer-use tools cannot reach a development build outside /Applications, so the maintainer drove the app's
Settings and main window; the store was read after each step.

1. **Pass.** `dnm set Mail`: plain (automatic), light (automatic), bottom-left, medium; `dnm check` listed all four as
   built in.
2. **Pass.** Defaults sits after General; General has no New Labels. Frosted, Light, Center, Large written to the
   store; `dnm check` and `--json` showed them (then with their source, since removed, below); Configuration agreed.
3. **Pass.** `dnm set Mail` on the defaults: frosted, light, center, large; the same request again reused that image
   (same creation time). `--size small` changed only the size; `--style automatic` then chose plain and kept the rest
   (a relabel). From the main window the label matched.
4. **Pass.** `dnm set Mail --style halo --position top`, then `dnm set Email`: halo at `top`, large. From the main
   window "Inbox" kept halo at `top`; Style and Preview opened on halo at `top`.
5. **Pass** (maintainer): Reset showed the built-in choices and turned itself off; no label changed.
6. **Pass.** The installed 0.5.0 (`0.5.0 build 68`) `dnm list` exited 1 with "The stored data is format 4, newer than
   this tool understands (3). Update the tool. Nothing was changed."; the manifest's SHA-1 was unchanged.
7. **Pass.** With `defaultSize` set in the dev app's preferences and a new empty store, the app wrote nothing to the
   store, `dnm check` listed every default as built in, and the preference was still there; it was then removed.
8. Waits for the 0.6.0 install.

**Decision from the checks (maintainer):** `dnm check`, its JSON and Configuration no longer say whether a default
was chosen or is built in; they list the values only (spec FR-014 amended).
