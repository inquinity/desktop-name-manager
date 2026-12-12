# Feature Specification: Shared label defaults and a Defaults pane

**Feature Branch**: `017-shared-defaults`

**Feature Directory**: `specs/017-shared-defaults`

**Created**: 2026-12-12

**Status**: Clarified 2026-12-12

**Target release**: 0.6.0 (roadmap F13; the second of the 0.6.0 features, after nine positions, spec 016)

**Input**: Maintainer request of 2026-12-12: a Defaults tab in Settings that mirrors every Style and Preview choice,
used for labels made from the main window without opening Style and Preview; and, reversing spec 014 FR-018, `dnm`
follows the defaults chosen in the app: "This does not mean that we are adding syntax for setting the defaults by CLI,
it just means that we will act consistently if the user uses both."

## Background

Today the app keeps four defaults for new labels (style, text color, position, size) in a "New Labels" section of
Settings › General. They apply only to labels made in the app (spec 014 FR-018). `dnm` always uses its built-in
defaults: automatic style and text color (chosen from the wallpaper), `bottom-left`, `medium`.

The two also differ when a labeled Desktop gets new text. The app keeps the label's options and changes only the text.
`dnm set` resets every option left out to the built-in defaults (spec 001, Clarifications).

The maintainer decided on 2026-12-12 (spec 014, Clarifications, Session 2026-12-12) that defaults belong to the person,
not to one interface, and recorded the rule this specification builds:

- an option typed on the command line always wins;
- an option left out takes the defaults chosen in the app;
- with none chosen, the built-in defaults apply;
- no command-line syntax sets the defaults;
- the defaults are kept in the label store the app and `dnm` share, not in the app's own preferences;
- defaults are for new labels: new text on a labeled Desktop keeps that label's options, in the app and in `dnm`,
  except options typed.

The accepted cost: a script that leaves options out follows the person's settings, so a script that must place a
label the same way everywhere names its options.

## Clarifications

### Session 2026-12-12

- Q: Should the label defaults stay in Settings › General or get a pane of their own? → A: A pane of their own, named
  "Defaults" (maintainer). In 0.6.0 they govern `dnm` as well as the app, so they no longer belong with the app's own
  behavior in General; mirroring Style and Preview (the position grid, the style choices, a color well) also needs
  more room than General has, and leaves room for options added later (FR-001, FR-002).
- Q: Are the defaults in effect shown? → A: Yes. `dnm check`, `dnm check --json` and the app's Configuration pane list
  the four defaults and where each comes from (chosen in the app, or built in), read-only (FR-014; story 4).
- Q: Does the Defaults pane offer a way back to the built-in defaults? → A: Yes, a "Reset to built-in defaults"
  control that sets all four choices back at once (FR-015).
- Q: How should an older release (0.5.x) meet a store that holds defaults? → A: Downgrading does not matter to the
  maintainer; make the best architectural choice. Chosen: the defaults live in the store's existing record with the
  labels, written in the same locked, all-or-nothing save, and the store's version is raised. One record means one
  lock, one save and one change signal for everything the app and `dnm` share; a separate file would need its own
  locking, versioning and change watching for four values. Raising the version makes 0.5.x refuse a 0.6.0 store with
  its existing "made by a newer version" message, instead of reporting it as damaged (spec 016) or, if the version
  stayed, silently dropping the defaults on its next save (FR-013). This supersedes spec 016's choice not to raise
  the version; the release note's way back (a fresh start) is unchanged.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Choose my defaults once, in one place (Priority: P1)

A person who always wants, say, large Frosted labels at the top centre sets that once in a Defaults pane in Settings.
Every quick label from the main window then comes out that way, and Style and Preview opens with those choices for a
Desktop that has no label yet.

**Why this priority**: it is the request itself, and the other stories depend on the defaults existing.

**Independent Test**: in Settings › Defaults, choose Frosted, Light, `top`, Large; label an unlabeled Desktop from the
main window's field; check the label has those options. Open Style and Preview on another unlabeled Desktop and check
it starts on those choices.

**Acceptance Scenarios**:

1. **Given** Settings is open, **When** the person opens the Defaults pane (directly after General), **Then** it says
   the choices are used for new labels in the app and by `dnm`, and it offers every choice Style and
   Preview offers: style (Automatic, Plain, Halo, Frosted), text color (Automatic, Light, Dark, Custom with a color),
   position (the nine positions as a three-by-three grid, as in Style and Preview) and size (Small, Medium, Large),
   each showing the current default.
2. **Given** defaults chosen in the pane, **When** the person labels an unlabeled Desktop from the main window's field,
   **Then** the label has exactly those options.
3. **Given** defaults chosen in the pane, **When** the person opens Style and Preview on an unlabeled Desktop, **Then**
   its choices start on the defaults, and the preview shows them.
4. **Given** Settings › General, **When** the person looks for the New Labels section, **Then** it is gone; the
   choices live only in the Defaults pane.
5. **Given** a person upgrading from 0.5.x who had chosen defaults in General, **When** 0.6.0 starts for the first
   time, **Then** the Defaults pane shows the same choices; nothing has to be chosen again.
6. **Given** a change in the Defaults pane, **When** it is made, **Then** labels already on Desktops are not changed.

---

### User Story 2 - The command line follows the same defaults (Priority: P1)

A person who uses both the app and `dnm` gets the same label from both when they leave options out.

**Why this priority**: it is the rule the maintainer decided; without it the Defaults pane would mean different things
in the two interfaces.

**Independent Test**: on a throwaway store (`DNM_STORE_DIR`), choose defaults in the app, then run `dnm set Mail` on an
unlabeled Desktop; `dnm show` reports the chosen options. Run `dnm set Mail --position top-left`; the position is
`top-left` and the rest are the defaults.

**Acceptance Scenarios**:

1. **Given** defaults chosen in the app, **When** the person runs `dnm set Mail` on an unlabeled Desktop, **Then** the
   label has the default style, text color, position and size, and the confirmation line names them.
2. **Given** the same defaults, **When** the person runs `dnm set Mail --size small`, **Then** the size is small and
   the other options are the defaults.
3. **Given** no defaults ever chosen, **When** the person runs `dnm set Mail`, **Then** the label has the built-in
   defaults (automatic style and color, `bottom-left`, `medium`), exactly as in 0.5.x.
4. **Given** a default of Frosted, **When** a script needs the automatic choice, **Then** it can name it:
   `--style automatic` and `--color automatic` are accepted, so every default can be overridden by name.
5. **Given** `dnm set --help`, **When** the person reads the options, **Then** it says that an option left out takes
   the defaults chosen in the app, else the built-in one, and names the built-in one.
6. **Given** a store chosen with `DNM_STORE_DIR`, **When** `dnm` or the app uses it, **Then** the defaults are that
   store's own; a throwaway store starts with none chosen.
7. **Given** several displays labeled in one command (spec 010), **When** options are left out, **Then** each label
   takes the same defaults.

---

### User Story 3 - New text keeps the label's look (Priority: P2)

A person renames a Desktop ("Mail" to "Email") and expects it to look the same, whichever interface they use.

**Why this priority**: it makes the two interfaces agree on relabeling; today they differ.

**Independent Test**: label a Desktop with `dnm set Mail --style halo --position top`; run `dnm set Email`; `dnm show`
reports Halo at `top`. Repeat with the app's main-window field.

**Acceptance Scenarios**:

1. **Given** a Desktop labeled Halo at `top`, **When** the person runs `dnm set Email`, **Then** the new label is Halo
   at `top`, with the same text color and size; only the text changes.
2. **Given** the same Desktop, **When** the person runs `dnm set Email --position right`, **Then** the position is
   `right` and the other options are kept from the old label.
3. **Given** a label whose style was chosen automatically, **When** its text changes, **Then** the style stays
   automatic and is chosen again for the new text (a longer text may cover a different part of the wallpaper).
4. **Given** the main window's field on a labeled Desktop, **When** the person types new text, **Then** the result is
   the same as `dnm set` with that text (unchanged from today in the app).
5. **Given** a Desktop with no label, **When** it is labeled, **Then** the defaults apply (stories 1 and 2).

---

### User Story 4 - See which defaults are in effect (Priority: P3)

A person troubleshooting why a script's label looks unexpected sees the defaults that `dnm` will use.

**Why this priority**: helpful but not needed for the rule to work (FR-014, confirmed 2026-12-12).

**Independent Test**: choose defaults in the app; run `dnm check`; it lists the defaults in effect and where they come
from (chosen in the app, or built in).

**Acceptance Scenarios**:

1. **Given** defaults chosen, **When** the person runs `dnm check` (or `dnm check --json`), **Then** the output lists
   style, text color, position and size, and says they were chosen in the app.
2. **Given** none chosen, **When** the person runs `dnm check`, **Then** it lists the built-in defaults as such.
3. **Given** the app, **When** the person opens Settings › Configuration, **Then** it shows the same defaults and
   sources as `dnm check`, read-only.
4. **Given** chosen defaults, **When** the person uses "Reset to built-in defaults" in the Defaults pane, **Then** all
   four choices show the built-in ones, `dnm check` reports them as built in, and no label changes.

---

### Edge Cases

- **Defaults changed while Style and Preview is open**: the open window keeps what the person has chosen in it; the
  new defaults apply the next time it opens on an unlabeled Desktop.
- **Defaults changed by the app while a `dnm` command runs**: the command uses the defaults it read when it started.
- **The stored defaults cannot be read** (for example a hand-edited store): `dnm` and the app use the built-in defaults
  for them and say so in `dnm check`; labels are never refused because of it, and the stored labels are not touched.
- **A default position at the middle row** (spec 016): stored and used like any other.
- **Custom text color** as a default: kept exactly; `dnm show` reports it as `#RRGGBB`, as for a typed color.
- **Two Macs, or a store moved between users**: defaults travel with the store, like the labels.
- **A relabel with `--style automatic` on a Halo label**: the typed option wins (story 3, scenario 2).
- **Downgrade to 0.5.x** with defaults stored: FR-013.
- **Undo** (`dnm undo`): brings back the previous label with its own options; defaults play no part.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Settings MUST have a pane named "Defaults", placed directly after General, that says at its top that its
  choices are used for new labels in the app and by `dnm`, and offers every label choice Style and Preview offers: style
  (Automatic, Plain, Halo, Frosted), text color (Automatic, Light, Dark, Custom with a chosen color), position (the
  nine positions, shown as the same three-by-three grid as Style and Preview) and size (Small, Medium, Large).
- **FR-002**: The New Labels section of Settings › General MUST be removed; its choices move to the Defaults pane.
- **FR-003**: A new label made in the app without Style and Preview (the main window's field) MUST take the defaults.
  Style and Preview MUST open on the defaults for a Desktop that has no label, and on the label's own options for a
  labeled Desktop (as today).
- **FR-004**: `dnm set` MUST take, for each option left out on a Desktop with no label, the default chosen in the app,
  else the built-in default (automatic style and text color, `bottom-left`, `medium`). An option typed MUST always
  win.
- **FR-005**: No command-line syntax MAY set or clear the defaults.
- **FR-006**: `--style` and `--color` MUST accept `automatic`, so a script can name every choice the defaults can hold.
- **FR-007**: The defaults MUST be kept in the label store the app and `dnm` share, so they follow `DNM_STORE_DIR`;
  they MUST NOT depend on the app's own preferences, and both MUST read the same values.
- **FR-008**: On the first start of 0.6.0, defaults the person chose in 0.5.x MUST be carried into the store once, if
  the store holds none; afterwards the store's values are the only ones used.
- **FR-009**: New text on a labeled Desktop MUST keep that label's style, text color, position and size, in `dnm` and
  in the app, except options typed with the command. An option that was automatic MUST stay automatic and be chosen
  again for the new text.
- **FR-010**: Changing the defaults MUST NOT change any existing label.
- **FR-011**: `dnm set --help`, the README and the command-line contract MUST say how an option left out is chosen:
  the label's own option on a relabel, else the defaults chosen in the app, else the built-in default.
- **FR-012**: If the stored defaults cannot be read, `dnm` and the app MUST use the built-in defaults, MUST NOT refuse
  to label, and MUST leave the stored labels untouched.
- **FR-013**: The defaults MUST be kept in the store's existing record, saved together with the labels under the same
  lock, and the store's version MUST be raised by one. A store of the previous version MUST be brought up to date on
  first use with no defaults chosen, its labels unchanged. An older release that meets the new version MUST refuse it
  with its existing "newer version" message and change nothing; the 0.6.0 release notes' Known gaps entry MUST say so,
  keeping the fresh-start way back (spec 016 FR-012, whose "version not raised" is superseded here). Under FR-012, a
  defaults entry that cannot be read MUST NOT make the rest of the record unreadable.
- **FR-014**: `dnm check`, `dnm check --json` and the app's Configuration pane MUST list the defaults in effect (style,
  text color, position, size) and, for each, whether it was chosen in the app or is the built-in one. They MUST NOT
  offer a way to change them (FR-005).
- **FR-015**: The Defaults pane MUST offer a "Reset to built-in defaults" control that sets all four choices back to
  the built-in ones (automatic style and text color, `bottom-left`, `medium`) at once; afterwards `dnm check` reports
  them as built in. It MUST NOT change any existing label (FR-010).
- **FR-016**: The release notes MUST state the change for scripts: an option left out now follows the person's
  defaults, and relabeling keeps the label's options; a script that must place a label the same way everywhere names
  every option.
- **FR-017**: The README, the command-line contract (spec 001), the app contracts (spec 014), the row for defaults in
  `docs/app-and-cli.md` and spec 001's and spec 014's superseded answers MUST be updated in the same change.

### Key Entities

- **Label defaults**: the person's choice of style, text color, position and size for new labels. Each is either
  chosen or the built-in one. Kept once per label store, shared by the app and `dnm`.
- **Label options**: the style, text color, position and size of one label, stored with it (unchanged). A relabel
  starts from these, not from the defaults.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: With the same defaults and the same text on the same Desktop, a label made from the main window and one
  made with `dnm set` and no options are identical (same options, same image).
- **SC-002**: A person can set all four defaults in one place, in under a minute, without opening Style and Preview.
- **SC-003**: With no defaults chosen, every 0.5.x script that labels unlabeled Desktops gives the same result, output
  and exit status on 0.6.0.
- **SC-004**: Changing the text of a label keeps its look in 100% of cases, whichever interface is used, unless an
  option is typed.
- **SC-005**: An upgrade from 0.5.x keeps the person's chosen defaults with no action from them.
- **SC-006**: A throwaway store never sees the person's real defaults, and live tests on it are not affected by them.

## Assumptions

- The defaults are global for the store, not per display or per Desktop; per-display defaults are not requested.
- The four options are the whole set; a new option added later (for example a font) joins the defaults in its own
  specification.
- The app's main-window field already keeps a label's options on relabel; only `dnm` changes for story 3.
- `dnm` and the app ship together; mixing versions happens only on a downgrade.
- Documented behavior that changes (spec 001's relabel answer, spec 014 FR-018) was decided by the maintainer on
  2026-12-12 and is a deliberate change for 0.6.0, called out in the release notes.
- No new permission, network use or private interface is needed (principles I to IV); the defaults hold no personal
  data beyond a color and three choices.
