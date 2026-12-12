# Research: Nine label positions

All decisions below come from reading the current sources (0.5.1 target) and the spec's clarifications of 2026-12-12.
No open questions remain.

## R1. Where the middle row goes

- **Decision**: the middle row's box is placed exactly halfway between the bottom row's box and the top row's box.
  `Painter.layout` already computes both vertical origins: `bottom = insetBottom + margin` and
  `top = height - max(insetTop, 40) - margin - box.height`. The middle row uses `(bottom + top) / 2`. Horizontally,
  `left` uses the existing `left` origin, `right` the existing `right` origin, and `center` the existing `middle`
  origin (`(width - box.width) / 2`, the one `top` and `bottom` use).
- **Rationale**: this is "the middle of the area between the menu bar and the Dock" (spec Q1, FR-004) expressed with
  the bounds the corners already respect, including the 40-point floor for a hidden menu bar. A bottom Dock raises the
  middle by half its height, as the spec says. The existing six branches are not touched, so their placement is
  unchanged (FR-002, SC-002).
- **Alternatives considered**: the middle of the whole screen (rejected by Q1); centring `center` horizontally in the
  visible frame (between a side Dock and the far edge): rejected, because `top` and `bottom` centre on the full width
  today and the middle column must line up with them.

## R2. Names, order and parsing

- **Decision**: add `left`, `center` and `right` to `Position` and reorder its cases to grid order (top row, middle
  row, bottom row, each left to right). The raw values (the stored and typed spellings) are unchanged for the six
  existing cases. Parsing stays `Position(rawValue: text.lowercased())`, so the new values are case-insensitive and no
  synonym such as `middle` is accepted (Q2, FR-005).
- **Rationale**: the error message (`LabelOptionParsing.choice`), shell completions (`Completions.values(of:)`) and the
  app's Settings picker all list `Position.allCases`, so ordering the cases gives grid order everywhere with no extra
  code (FR-006, FR-007, FR-010). `Codable` uses the raw values, so case order does not affect the store.
- **Alternatives considered**: a separate ordered list for display: rejected as a second source of truth.

## R3. Text alignment and the editor's chip previews

- **Decision**: `Painter.alignment(for:)` becomes an exhaustive switch with no `default`: left column `.left`, middle
  column `.center`, right column `.right`. `StyleChips.alignment(_:)` gains `.leading`, `.center` and `.trailing` for
  the middle row. `PositionName.of(_:)` gains "Left", "Center" and "Right".
- **Rationale**: an exhaustive switch makes the compiler find every place a new position must be handled; today's
  `default: .left` would silently give `center` left-aligned text.
- **Alternatives considered**: none.

## R4. The editor's position grid

- **Decision**: `PositionGrid` gets three rows built from `Position.allCases` in groups of three, so the grid and the
  enum cannot disagree. Each cell keeps its accessibility label (the position's name, as in `PositionName`) and the
  selected trait.
- **Rationale**: FR-009; spec 014's grid cells are already accessible, only the rows change.
- **Alternatives considered**: hard-coding the third row (today's approach): rejected for the reason above.

## R5. Reading a 0.6.0 store with 0.5.x (downgrade)

- **Decision**: no store change (format stays as is, `schemaVersion` unchanged), per Q3. Recorded as a known gap in
  the 0.6.0 release notes.
- **Finding**: `Store.loadManifest` decodes the whole manifest; an unknown `Position` raw value fails that decode, and
  0.5.x reports "The stored data is damaged and was left alone" for every command that reads the store, until no
  stored record names a new position. Every stamp record in the manifest (active, superseded or removed, kept until
  cleanup deletes it) carries its label with the position; undo records do not (they refer to stamps by id).
- **Way back (corrected 2026-12-12 after the independent review)**: the first draft said to remove the new-position
  labels and run `dnm cleanup --days 0`. That is unsafe: with zero days, cleanup also deletes every *active* labeled
  image that is not on screen at that moment (reason "not seen"), at any position, so other Desktops would lose their
  wallpaper image. No cleanup setting removes only the retired new-position records. The safe way back is a fresh
  start: with 0.6.0, remove every label (`dnm remove` on each labeled Desktop; this restores the person's wallpapers),
  then delete the data folder `dnm about` names (display aliases are lost and set again), then downgrade. Quickstart
  scenario 6 checks it.
- **Alternatives considered**: raising `schemaVersion` (rejected by Q3: it would refuse every 0.6.0 store, not only
  ones using the new positions); a lenient decoder in 0.5.x (impossible: it is already released).

## R6. Proving the six existing positions did not move (SC-002)

- **Decision**: before changing `Painter`, add a unit test that records `Painter.layout` boxes for the six existing
  positions over a few fixed geometries (with and without a bottom Dock, a side Dock and a hidden menu bar) and
  checks them against literal expected rectangles. It must pass before and after the change. Label reuse keys
  (`ReuseKey`) include the position's raw value, so existing reused stamps keep matching.
- **Rationale**: layout is pure arithmetic over the geometry, so equal boxes and alignments mean identical pixels;
  this runs in CI without the local wallpaper samples.
- **Alternatives considered**: pixel comparisons over `wallpaper-samples/`: kept as the local legibility sweep and
  preview snapshot run, but not usable in CI. (Corrected during implementation: only the preview snapshots iterated
  `Position.allCases`; the legibility sweep checked the default position alone and was extended to all nine.)

## R7. Tests that grow on their own

`PainterTests.everyPositionKeepsTheBoxOnScreenClearOfTheMenuBarAndDock` and `PreviewSnapshotTests` take
`Position.allCases`, so they cover the nine positions without edits. New tests: R6's fixed-layout test, middle-row
placement and alignment, parsing of the three new values and of `CENTER`, the error's grid order, completions offering
nine values, `show --json` reporting `center`, the Settings and editor names.
