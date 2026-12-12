# Data Model: Nine label positions

## Position

Where a label sits on the screen. Stored with each label (in every stamp record of the manifest) and as the app's
new-label default (`defaultPosition` in the app's user defaults).

| Row \ Column | Left | Centre | Right |
|---|---|---|---|
| Top | `top-left` | `top` | `top-right` |
| Middle | `left` (new) | `center` (new) | `right` (new) |
| Bottom | `bottom-left` (default) | `bottom` | `bottom-right` |

- **Spelling**: the raw values above are the only accepted spellings, case-insensitive on input (FR-005); output and
  storage always use them lower-case.
- **Order**: grid order, row by row, left to right. Every list of positions (error message, completions, Settings
  picker, editor grid) uses it (research R2).
- **Default**: `bottom-left`, unchanged (FR-002).
- **Placement**: column gives the horizontal origin and text alignment (left, centre, right); row gives the vertical
  origin (bottom row, top row, or halfway between them; research R1).
- **Reuse key**: includes the raw value, so a label at a new position never reuses a stamp made for another position.

## Compatibility

- **Store**: format 3, unchanged; no migration. 0.6.0 reads every 0.5.x store unchanged.
- **Downgrade**: 0.5.x cannot read a store in which any record names a new position (it reports the stored data as
  damaged and changes nothing). Known gap, release-noted with the way back (research R5).
- **App settings**: a `defaultPosition` of `left`, `center` or `right` read by a 0.5.x app falls back to
  `bottom-left` (the existing fallback for an unknown value); nothing fails.
