# Contract delta: `dnm` and shared defaults

Amends `specs/001-labels-and-cli/contracts/cli.md` (`dnm set`, `dnm check`, exit codes, store format) and
`specs/007-shell-completions/contracts/cli.md` (§1, values offered). Those files are edited in the same change; this
file records the delta.

## How `dnm set` chooses an option left out

For each of `--style`, `--color`, `--position`, `--size` (data-model.md, Resolution):

1. typed → that value;
2. the Desktop already has a label → that label's value (a style or color that was automatic stays automatic and is
   chosen again for the new text);
3. a default chosen in the app's Defaults pane, for the store in use → that default;
4. else the built-in default: style and color chosen from the wallpaper, `bottom-left`, `medium`.

With no default chosen, an unlabeled Desktop is labeled exactly as by 0.5.x. A relabel without options now keeps the
label's look; 0.5.x reset it (spec 001's answer, superseded). No option or command sets, clears or prints the defaults
except `dnm check` (below).

## `--style` and `--color`

| Option | Values |
|---|---|
| `--style` | `automatic`, `plain`, `halo`, `frosted` |
| `--color` | `automatic`, `light`, `dark`, `#RRGGBB` |

- Case-insensitive, as before. `automatic` means "choose from the wallpaper", whatever the defaults say.
- Unknown values exit `2`, change nothing, and list `automatic` first among the accepted values.
- Completions offer `automatic` first, then the other values.

## Help text (`dnm set --help`)

```
--style <style>         automatic, plain, halo or frosted. Left out: the
                        Desktop's current style, else the default chosen in
                        the app, else automatic.
--color <color>         automatic, light, dark or #RRGGBB. Left out: as
                        --style; built in: automatic.
--position <position>   top-left, top, top-right, left, center, right,
                        bottom-left, bottom or bottom-right. Left out: as
                        --style; built in: bottom-left.
--size <size>           small, medium or large. Left out: as --style; built
                        in: medium.
```

The exact wrapping follows swift-argument-parser; the words are the contract. The discussion under the options adds:
"A script that must place a label the same way on every Mac names every option."

## `dnm check`

A new item, after Aliases:

```
   Label defaults     frosted (chosen in the app), automatic text color (built in), center (chosen in the app), large (chosen in the app)
```

- State `info` (no leading mark). With an unreadable entry the state is `attention` and the item ends with
  `<option> could not be read; the built-in one is used.`, with `fix`: `Choose it again in the app's Settings › Defaults.`
- `--json`: the item as every other, plus a new top-level object (new fields are allowed by the stability rule):

```json
{
  "items": [ ... ],
  "defaults": {
    "style":     { "value": "frosted",   "source": "app" },
    "textColor": { "value": "automatic", "source": "built-in" },
    "position":  { "value": "center",    "source": "app" },
    "size":      { "value": "large",     "source": "app" }
  }
}
```

`source` is `app` or `built-in`; an unreadable entry reports its built-in value with `source` `built-in` and the item
says why. Still read-only: no lock, no change.

## Store format and exit codes

- The manifest is format 4 (data-model.md). A format 3 store is read without change and saved as format 4 at its next
  write. A format above 4 exits `1` with the existing "newer than this tool understands" message.
- 0.5.x meeting a format 4 store exits `1`: `The stored data is format 4, newer than this tool understands (3). Update
  the tool. Nothing was changed.`

## Unchanged

`dnm show`, `dnm list`, `dnm undo`, `dnm remove`, the confirmation line of `dnm set`, all exit codes and existing JSON
fields.
