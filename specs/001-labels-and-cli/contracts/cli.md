# Contract: `dnm` command-line interface

The binary is `dnm`. The same binary is installed as `desktop-name` and behaves
identically (FR-013). Commands never prompt and never read from standard input.

```text
dnm set [<display>] <label> [--label <text>] [--display <name>]... [--desktop <n>] [--position <p>] [--size <s>] [--style <look>] [--color <c>]
dnm remove [<display> ...] [--display <name>]... [--desktop <n>]
dnm undo   [<display> ...] [--display <name>]... [--desktop <n>]
dnm show   [<display>] [--display <name>] [--desktop <n>] [--json]
dnm cleanup [--days <n>] [--yes] [--json]   (replaced `dnm prune` in 0.2.1; spec 009)
dnm about
dnm check  [--json]
dnm list   [--json]
dnm displays [--json]
dnm alias [<name> [<display>]] [--remove <name>] [--json]   (spec 006)
dnm --help | dnm <command> --help | dnm --version
```

Several displays for `set`, `remove` and `undo`: `specs/010-several-displays/contracts/cli.md`.

## Common behavior

- **Target**: commands that act on a Desktop (`set`, `remove`, `undo`, `show`) act on the
  current Desktop of the display chosen by `--display`, or of the main display when it is
  omitted (FR-023).
- **`--display <value>`**: `main`; or a display's name as macOS shows it
  (case-insensitive); or an alias (spec 006); given as the first word or with `--display` (the reading of the words and the errors are in `specs/008-positional-display/contracts/cli.md`); or the beginning of a name that exactly one connected display's name starts with, in the
  order of `specs/006-display-aliases/contracts/cli.md` §4. No match or
  more than one match exits `2`, prints the candidates, and changes nothing. Numbers and
  position keywords are not accepted.
- **Short options** (decided 2026-10-09, spec 008): the only short options are `-h` (help, from the parser) and `-q`
  (quiet mode, decided in spec 011, 0.3.0; accepted before or after the command name). A short option is allowed only if its letter is the near-universal convention, means the
  same thing in every command that has it, and is typed often at the keyboard rather than in scripts. Options that
  delete or confirm (`--yes`, `--remove`), `--json`, `--display`, `--desktop`, `--label` and the look options have
  none. A new short option needs a decision recorded in a spec. (`alias -d` of 0.1.1 was removed in 0.2.0.)
- **Housekeeping**: every command first drops undo records older than the undo window (60 seconds) and deletes
  our own unreferenced files older than 30 minutes; it never deletes an applied labeled image (FR-018, FR-026;
  amended 2026-10-13). It prints nothing about this unless it fails.
- **Streams**: results on standard output; messages, warnings, notes and errors on standard
  error. With `--json`, standard output holds exactly one JSON document and nothing else. In quiet mode (`-q`,
  `--quiet` or `DNM_QUIET=1`; spec 011, amended 2026-11-09) warnings (`dnm: warning: `) and notes (`dnm: note: `)
  are not printed; errors and messages always are.
- **No change on failure**: any command that exits non-zero leaves the wallpaper as it
  found it.

## `--desktop <n>` (set, remove, undo, show)

Acts on Desktop `n` of the chosen display, numbered as Mission Control numbers them, then returns to the
Desktop the display started on (FR-027). Not given: no switching and no permission. Given, it always
switches (to learn where the display is), so it needs the Accessibility permission and the "Move left/right a space" shortcuts; the
Desktops slide on screen and the person must not type meanwhile.

| Situation | Exit | Message (standard error) |
|---|---|---|
| `n` is not a positive whole number | 2 | `--desktop takes a Desktop number, 1 or more.` |
| The display has fewer than `n` Desktops | 2 | `<display> has <k> Desktops; there is no Desktop <n>. Nothing was changed.` |
| Accessibility not granted | 1 | One sentence saying why it is needed, e.g. `--desktop needs the Accessibility permission to switch Desktops.`; `dnm check` says where to grant it (amended 2026-11-10). Never prompts. |
| Shortcuts turned off | 1 | Names the two shortcuts and where to turn them on. |
| A step cannot be confirmed | 1 | Says so; the display is returned to its starting Desktop. |
| The person (or another app) switched Desktops meanwhile | 1 | Says so and that `dnm` did not switch back (the position is unknown); if it happened while labeling, says to check with `dnm show`. |

The `set` confirmation names the Desktop when `--desktop` was given, for example
`Labeled "LABEL1" on DP, Desktop 2 (plain, light text, bottom-left, medium).` Labeling Desktop 1 adds no
note: new Desktops copying the left-most Desktop's wallpaper is documented in the README (FR-028).

## `dnm cleanup` (formerly `dnm prune`)

Replaced `dnm prune` in 0.2.1; the contract is `specs/009-stamp-reuse-and-cleanup/contracts/cli.md`. In short: it lists
labeled images that no Desktop is known to show and that were retired, or last seen, at least `--days` days ago
(default 30), with why, how old and the space they use; says plainly that a Desktop not on screen might still show one;
asks on a terminal (or needs `--yes`) before deleting; and never deletes an image shown on a current Desktop (an image
an undo would bring back is not kept: amended 2026-10-13). `dnm prune` exits 2 and names `cleanup`.

## `dnm set [<display>] <label>`

Labels the target Desktop. A label is 1 to 30 characters after trimming, on one line, with no control
characters (escape, tab and so on) or text-direction marks; emoji are allowed and count as one
character each (FR-006, FR-007). A rejected label exits `2`.

| Option | Values | Built-in default |
|---|---|---|
| `--position` | `top-left`, `top`, `top-right`, `left`, `center`, `right`, `bottom-left`, `bottom`, `bottom-right` (the middle row since 0.6.0, spec 016) | `bottom-left` |
| `--size` | `small`, `medium`, `large` | `medium` |
| `--style` | `automatic`, `plain`, `halo`, `frosted` (`automatic` since 0.6.0, spec 017) | `automatic` (chosen from the wallpaper) |
| `--color` | `automatic`, `light`, `dark`, or `#RRGGBB` (`automatic` since 0.6.0) | `automatic` |

- An option the user leaves out is chosen in this order (since 0.6.0, spec 017; it replaces FR-009's "never
  inherit"): on a Desktop that already has a label, that label's own option (a style or color chosen
  automatically stays automatic and is chosen again for the new text); else the default chosen in the app's
  Settings › Defaults for the store in use; else the built-in default above. No option sets the defaults.
- Help text: `--style` says "Left out: the Desktop's current style, else the default chosen in the app, else
  automatic."; the others "Left out: as --style; built in: <value>."; the discussion adds "A script that must place a
  label the same way on every Mac names every option."
- An unknown `--style` or `--color` lists `automatic` first: `Use one of: automatic, plain, halo, frosted.`,
  `Use automatic, light, dark, or #RRGGBB.`
- Output (human): one line naming the display, the label, and the style and color chosen,
  for example `Labeled "Email" on Built-in Display (frosted, light text, bottom-left, medium).`
- Replacing an existing label keeps the recorded original.
- Exits `3` without changes on unsupported wallpaper (FR-014); `2` on invalid input.

## `dnm remove`

Restores the target Desktop's original image, placement and fill color exactly (FR-008).

- If the Desktop has no label: prints `No label on <display>.`, changes nothing, exits `0`.
- If the original file cannot be found (moved without a resolvable bookmark, or deleted):
  prints why and what to do (choose a wallpaper in System Settings), changes nothing,
  exits `1`.

## `dnm undo`

Reverses the most recent `set`, `replace` or `remove` made on the display, if it is within
the undo window (60 seconds) and the display's current wallpaper still equals what that change produced
(FR-022). One level only.

- Output states what was restored, for example `Restored label "Email" on Built-in Display.` or
  `Restored the original wallpaper on Built-in Display.` (amended 2026-10-13: no longer says how long ago).
- Exits `1` with a reason and no change when there is nothing to undo, the undo window has
  expired, the current wallpaper no longer matches, or the needed file is gone.

## `dnm show`

Prints the target Desktop's label details: text, look, text color, position, size, which of
those were chosen automatically, when it was set, and whether an original is recorded.
A Desktop with no label prints `No label on <display>.` and exits `0`.

JSON shape:

```json
{
  "display": { "name": "Built-in Display", "isMain": true },
  "labeled": true,
  "label": {
    "text": "Email",
    "look": "frosted",
    "textColor": "light",
    "position": "bottom-left",
    "size": "medium",
    "automatic": ["look", "textColor"]
  },
  "createdAt": "2026-09-30T14:03:11Z",
  "originalRecorded": true,
  "stampMissing": false
}
```

## `dnm list`

Lists every labeled Desktop the tool knows plus the current Desktop of each connected
display, with the current ones marked (FR-011). Human output always ends with the line:

```text
Only labeled and current Desktops are shown.
```

JSON shape (the same sentence appears as `scope`):

```json
{
  "scope": "Only labeled and current Desktops are shown.",
  "desktops": [
    {
      "display": "Built-in Display",
      "connected": true,
      "current": true,
      "label": "Email",
      "stampMissing": false
    },
    {
      "display": "LG HDR 4K",
      "connected": true,
      "current": true,
      "label": null
    }
  ]
}
```

- `label` is `null` for a current Desktop with no label.
- `stampMissing` is `true` when the stamp file for a labeled Desktop is gone. `set` rebuilds
  it from the recorded original and `remove` still restores the original. Human output of
  `show` and `list` says so in words.
- A labeled Desktop whose display is not connected has `"connected": false`.
- The JSON never includes display UUIDs or file paths.

## `dnm displays`

Lists connected displays by the names `--display` accepts, marking the main display
(FR-024).

```text
Built-in Display   (main)
LG HDR 4K
```

```json
{ "displays": [ { "name": "Built-in Display", "isMain": true },
                { "name": "LG HDR 4K", "isMain": false } ] }
```

## `dnm about`

Prints the tool's name, version (as `--version` prints it), license, source location, data directory
(home shown as `~`), the permissions statement, and the acknowledgements (FR-030). Exit `0`. No JSON form.
The acknowledgements end the output:

```text
Acknowledgements:
  swift-argument-parser 1.8.2 - Apache License 2.0 with Runtime Library Exception
    https://github.com/apple/swift-argument-parser/blob/1.8.2/LICENSE.txt
Full license texts are in Licenses/.
```

## `dnm check`

Prints one line per item, in this order: macOS (version and chip), Separate Spaces, Displays (main
marked), Aliases (spec 006), Label defaults (since 0.6.0, spec 017: each default in effect and whether it was chosen
in the app or is built in; `fix` when a stored entry cannot be read), Accessibility (for the app running `dnm`), Space shortcuts (always "cannot be read", with where to
look), Stored labels (active labels, images, space, what `cleanup` could
free). Each line starts with `ok`, `fix`, `?` or nothing (information); a `fix` or `?` line is followed by
how to fix or where to look. Changes nothing, takes no lock and never prompts for a permission (FR-031).
Exit `0`. `--json`: `{ "items": [ { "name", "state": "ok" | "attention" | "unknown" | "info", "detail",
"fix": string or null } ], "defaults": { "style" | "textColor" | "position" | "size": { "value", "source": "app" |
"built-in" } } }` (`defaults` since 0.6.0; left out when the store cannot be read).

## Exit codes (FR-013)

| Code | Meaning |
|---|---|
| `0` | Success, including "nothing to remove". |
| `1` | Failure: file access denied (the system's error is shown), file missing, disk error, undo not possible, a newer manifest format. |
| `2` | Invalid input: bad label, bad option value, unknown or ambiguous `--display`. |
| `3` | Unsupported wallpaper (dynamic, catalog, video, shuffle, or none reported). |
| `130` | `cleanup --scan` stopped with Ctrl-C; nothing was deleted (spec 012). |

## Stability

The command names, option names, exit codes and JSON field names above are the contract
for scripts. New JSON fields may be added; existing ones are not renamed or removed
without a major version.
