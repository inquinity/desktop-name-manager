# Contract delta: `dnm` and nine positions

Amends `specs/001-labels-and-cli/contracts/cli.md` (`dnm set`, `dnm show`, `dnm list`) and
`specs/007-shell-completions/contracts/cli.md` (§1). Those files are edited in the same change; this file records the
delta.

## `dnm set --position`

| Option | Values | Default |
|---|---|---|
| `--position` | `top-left`, `top`, `top-right`, `left`, `center`, `right`, `bottom-left`, `bottom`, `bottom-right` | `bottom-left` |

- Values are case-insensitive (`CENTER` is `center`). No other spelling is accepted (`middle` is an error).
- Help text: `top-left, top, top-right, left, center, right, bottom-left (default), bottom or bottom-right.`
- An unknown value exits `2`, changes nothing, and prints:
  `Unknown position "<value>". Use one of: top-left, top, top-right, left, center, right, bottom-left, bottom, bottom-right.`
- Confirmation line, for example: `Labeled "Email" on Built-in Display (frosted, light text, center, medium).`

## Placement

| Position | Horizontal | Vertical | Text |
|---|---|---|---|
| `left` | against the left side, the corners' margin | halfway between the bottom row and the top row | left-aligned |
| `center` | the horizontal middle `top` and `bottom` use | as `left` | centred |
| `right` | against the right side, the corners' margin | as `left` | right-aligned |

The six existing positions are placed exactly as in 0.5.x.

## Reports

`dnm show` (`position:   center`) and `dnm show --json` (`"position": "center"`) report the new positions by their
names. `dnm list` reports labels by their text only, so it is unchanged. No other field changes.

## Completions

`--position` offers the nine values in the order above (`Position.allCases`).
