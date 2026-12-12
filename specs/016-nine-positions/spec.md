# Feature Specification: Nine label positions

**Feature Branch**: `016-nine-positions`

**Feature Directory**: `specs/016-nine-positions`

**Created**: 2026-12-12

**Status**: Clarified 2026-12-12

**Target release**: 0.6.0 (a new capability, so a minor version; the first of the 0.6.0 features)

**Input**: Maintainer request of 2026-12-12: a label can sit at the left, centre or right of the top and bottom edges,
but not halfway up the screen. Complete the grid with a middle row, confirmed as:

```
top-left     top     top-right
left         center  right
bottom-left  bottom  bottom-right
```

## Background

A label has one of six positions today (spec 001, `dnm set --position`; spec 014, the editor's position grid and the
default in Settings): `top-left`, `top`, `top-right`, `bottom-left` (the default), `bottom` and `bottom-right`. A
one-word position is centred along the edge it names. The three new positions follow the same pattern: `left` and
`right` are halfway up the screen against that side, and `center` is the middle of the screen.

The later 0.6.0 features build on this one and get their own specifications: a Defaults pane in Settings that mirrors
Style and Preview, a Style and Preview window that floats free of the menu bar, and a more visible way into Style and
Preview from the main window. Each shows the nine positions.

## Clarifications

### Session 2026-12-12

- Q1: Is the vertical middle of `left`, `center` and `right` the middle of the whole screen, or of the area between
  the menu bar and the Dock? → A: The area between the menu bar and the Dock, so the label looks centred among the
  person's windows (FR-004).
- Q2: Is `middle` accepted as another spelling of `center`? → A: No. Exactly the nine names of the confirmed grid, so
  what the person types is what `dnm show` prints (FR-005).
- Q3: What happens when an older release (0.5.x) reads a store holding a label at a new position? → A: Accepted as a
  known gap on downgrade, listed under "Known gaps" in the 0.6.0 release notes; the store's version is not raised
  (FR-012). Found after the answer, from the store code: 0.5.x cannot read such a store at all (every command that
  reads it reports the stored data as damaged and leaves it alone), not just the one label; raising the version would
  instead refuse every 0.6.0 store, with a clearer message. The answer stands unless the maintainer changes it.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Place a label halfway up the screen from the command line (Priority: P1)

A person who keeps the corners and edges clear (a dock of their own, widgets, a busy wallpaper) labels a Desktop at
the left or right side, halfway up, or in the middle of the screen, with `dnm set --position left|center|right`.

**Why this priority**: the positions themselves are the feature; the command line is the smallest complete way to use
them, and the app's controls use the same placement.

**Independent Test**: on a throwaway store (`DNM_STORE_DIR`), run `dnm set Mail --position center` and check the label
is drawn in the middle of the screen; repeat for `left` and `right`; `dnm show` reports the position given.

**Acceptance Scenarios**:

1. **Given** a Desktop with a still wallpaper, **When** the person runs `dnm set Mail --position left`, **Then** the
   label sits against the left side at the same margin as `top-left` and `bottom-left`, its middle halfway up the
   screen, its text aligned left, and the confirmation line names `left`.
2. **Given** the same Desktop, **When** the person runs `dnm set Mail --position center`, **Then** the label's middle
   is the middle of the screen (see FR-004) and its text is centred.
3. **Given** the same Desktop, **When** the person runs `dnm set Mail --position right`, **Then** the label sits
   against the right side at the same margin as the right-hand corners, halfway up, its text aligned right.
4. **Given** a label at `center`, **When** the person runs `dnm show` (or `dnm show --json`), **Then** the position is
   reported as `center`. (`dnm list` reports labels by their text only.)
5. **Given** a label at `left`, **When** the person runs `dnm remove`, **Then** the original wallpaper and its
   placement are restored exactly, as for any other position.
6. **Given** any of the new positions, **When** the person types `--position` and asks the shell to complete it,
   **Then** all nine positions are offered.
7. **Given** a mistyped value, **When** the person runs `dnm set Mail --position middel`, **Then** nothing changes,
   the exit status is 2, and the message lists the nine accepted values in grid order (top row, middle row, bottom
   row, each left to right).

---

### User Story 2 - Choose a middle position in the app (Priority: P2)

A person using the menu-bar app picks one of the new positions in Style and Preview and sees it in the preview before
applying it; they can also make one of them the position for new labels.

**Why this priority**: the app is how most people label; it depends on Story 1's placement.

**Independent Test**: open Style and Preview, choose each cell of the middle row, check the preview moves there, apply
one, and check the Desktop matches the preview. In Settings, set the new-label position to `center` and label a new
Desktop from the main window.

**Acceptance Scenarios**:

1. **Given** Style and Preview is open, **When** the person looks at the position control, **Then** it is a grid of
   three rows of three, laid out as the positions sit on the screen, with the current position selected.
2. **Given** Style and Preview is open, **When** the person chooses the middle-row centre cell, **Then** the preview
   shows the label in the middle of the screen, and Apply puts it there.
3. **Given** a VoiceOver user, **When** they move through the grid, **Then** each cell is read by its position name
   (for example "Center", "Left", "Top right") and the selected one is announced as selected.
4. **Given** Settings, **When** the person opens the new-label Position choice, **Then** all nine positions are
   offered, in grid order, and a chosen middle position is used for the next new label from the main window and the
   editor.
5. **Given** Style and Preview with Automatic style, **When** the person chooses a middle position, **Then** the
   automatic style and text color are chosen from the part of the wallpaper the label now covers, as for the other
   positions.

---

### User Story 3 - Nothing changes for existing labels and scripts (Priority: P1)

A person who already uses labels and scripts upgrades and sees no difference until they choose a new position.

**Why this priority**: the change must be purely additive; scripts and stored labels are relied on daily.

**Independent Test**: with a store written by 0.5.x holding labels at each of the six existing positions, upgrade,
run `dnm list` and `dnm show`, relabel and remove; run an existing script that passes `--position top`.

**Acceptance Scenarios**:

1. **Given** labels stored by 0.5.x at any of the six existing positions, **When** 0.6.0 reads them, **Then** they are
   reported, relabeled and removed exactly as before.
2. **Given** a script that passes any of the six existing values, **When** it runs on 0.6.0, **Then** the result, the
   output and the exit status are the same as on 0.5.x.
3. **Given** no `--position`, **When** the person labels a Desktop, **Then** the label goes to `bottom-left`, as
   before.
4. **Given** the same text and options at an existing position, **When** a label is drawn on 0.6.0, **Then** it is
   placed exactly where 0.5.x placed it (no shift of existing positions).

---

### Edge Cases

- **Label wider than the screen** at `left`, `center` or `right`: scaled down to fit, as for every position today.
- **Very small display**: the box stays fully on screen, as for every position today.
- **Dock at the left or right**: `left` and `right` keep clear of it, as the left and right corners do today.
- **Dock at the bottom, menu bar at the top**: "halfway up" is halfway between them (FR-004).
- **A centred label under windows or desktop icons**: the person's choice; nothing warns.
- **Frosted style** at a middle position: the frosted box is placed and sized the same way as at the other positions.
- **Labels reused across Desktops** (spec 009): a label at a new position is a different label from the same text at
  another position, so it is drawn and stored on its own, and an identical one is reused.
- **Downgrade**: a store holding a label at a new position, read by 0.5.x: FR-012.
- **Case**: `--position CENTER` is accepted, as the other values are case-insensitive today.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The command line and the app MUST accept nine positions: `top-left`, `top`, `top-right`, `left`,
  `center`, `right`, `bottom-left`, `bottom`, `bottom-right`.
- **FR-002**: The six existing values MUST keep their names, placement and meaning; `bottom-left` MUST stay the
  default for `dnm` and for the app's new labels when no default has been chosen.
- **FR-003**: `left` and `right` MUST place the label against that side at the same side margin as the corners of
  that side, with its vertical middle at the middle given by FR-004; text MUST align to that side.
- **FR-004**: `center` MUST place the label's middle at the horizontal middle used by `top` and `bottom` today and at
  the vertical middle of the area between the menu bar and the Dock (the same area the corners keep clear of), so a
  bottom Dock moves it up by half the Dock's height; its text MUST be centred.
- **FR-005**: The accepted spellings MUST be exactly the nine above, case-insensitive; `middle` and other synonyms
  are not accepted.
- **FR-006**: An unknown position MUST change nothing, exit with status 2, and list the accepted values in grid order:
  `top-left, top, top-right, left, center, right, bottom-left, bottom, bottom-right`.
- **FR-007**: `dnm set --help` MUST list the nine values and name `bottom-left` as the default; shell completions for
  `--position` MUST offer all nine.
- **FR-008**: Every place that reports a label's position (the `set` confirmation line, `dnm show` and
  `dnm show --json`) MUST report the new positions by the names in FR-001. (`dnm list` reports only the label's text;
  corrected 2026-12-12 during implementation.)
- **FR-009**: Style and Preview's position control MUST be a three-by-three grid matching the screen, with an
  accessible name per cell and the selected cell marked.
- **FR-010**: The app's new-label Position setting MUST offer all nine positions, in grid order, named as in the
  editor.
- **FR-011**: Automatic style and text color, label reuse, undo and remove MUST work for the new positions exactly as
  for the existing ones.
- **FR-012**: The store's version MUST NOT be raised for this feature. That an older `dnm` or app cannot read a store
  holding a label at a new position MUST be listed under "Known gaps" in the 0.6.0 release notes, with the way back:
  remove every label with 0.6.0 (restoring the person's wallpapers), then delete the data folder before downgrading
  (research R5; corrected 2026-12-12 after the independent review). *(0.6.0 raises the store's version anyway, to 4,
  for spec 017's shared defaults (its FR-013); the Known gaps entry is now that one.)*
- **FR-013**: The README, the command-line contracts (specs 001 and 007), the app contracts (spec 014) and the release
  notes MUST describe the nine positions in the same change.

### Key Entities

- **Position**: where a label sits on the screen; one of nine named cells of a three-by-three grid (rows top, middle,
  bottom; columns left, centre, right). Stored with each label and in the app's new-label default.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A person can put a label at any of the nine positions with one command or one click in the editor.
- **SC-002**: Labels at the six existing positions are drawn identically to 0.5.x (pixel for pixel on the local sample
  wallpapers), and every existing script and stored label works unchanged.
- **SC-003**: On every local sample wallpaper, a label at each new position is fully on screen, clear of the menu bar
  and Dock, and as legible as the same label at the existing positions (the legibility sweep passes for all nine),
  except the accepted limitation below.
- **SC-004**: The preview in Style and Preview matches the applied label for each of the nine positions.
- **SC-005**: Removing a label at any new position restores the original wallpaper and its placement exactly.

## Known limitations

- **Sample 2 at `right`** (accepted by the maintainer, 2026-12-12): of the 81 local sample and position pairs, this
  one is 93.6% legible, below the 95% rule. Automatic picks Halo with white text because most of the label sits on a
  dark area; the last letters run onto a lighter edge and pale sky. The label still reads clearly, and Frosted there
  is 99.2% legible. Making Automatic stricter about Halo would change its choice at the six existing positions too
  (SC-002), so it is not done here. The legibility sweep accepts this one case down to 93%; any drop below that, or
  any other case under 95%, still fails.

## Assumptions

- "Centred along that axis" for the one-word names is the existing convention (`top`, `bottom`), so `left`, `right`
  and `center` need no further explanation in the help.
- The margin from the sides is the one the corners use today; no new spacing setting.
- Positions remain a fixed set; drag-to-place labels stay on the roadmap and are out of scope.
- No new permission, network use or private interface is needed (principles I to IV).
- `dnm` and the app ship together, so a store is normally read only by the same release that wrote it; mixing versions
  happens only on a downgrade.
