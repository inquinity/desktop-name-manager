# Contract delta: the app and nine positions

Amends `specs/014-menu-bar-app/contracts/app-ui.md` (§Editor, §Settings window › General › New Labels) and
`specs/014-menu-bar-app/contracts/app-settings.md` (`defaultPosition`). Those files are edited in the same change.

## Style and Preview: Position

- A grid of three rows of three cells, laid out as the positions sit on the screen (top row first), with the current
  position filled in the accent color.
- Choosing a cell moves the label in the preview and in the style chips' small renders; Apply puts it there.
- Accessibility: each cell is a button named for its position: "Top left", "Top", "Top right", "Left", "Center",
  "Right", "Bottom left", "Bottom", "Bottom right"; the selected cell has the selected trait.

## Settings › General › New Labels › Position

*(Since spec 017, 0.6.0, this is Settings › Defaults › Position, which uses the editor's grid instead of a menu.)*

- A menu of the nine positions in grid order, named as above. The chosen value is the position of new labels from the
  main window and the editor.

## App settings

| Key | Type and values | Default |
|---|---|---|
| `defaultPosition` | String: `top-left`, `top`, `top-right`, `left`, `center`, `right`, `bottom-left`, `bottom`, `bottom-right` | `bottom-left` |

An unknown value still falls back to `bottom-left`.
