# Feature Specification: Style and Preview in its own window

**Feature Branch**: `018-style-preview-window`

**Feature Directory**: `specs/018-style-preview-window`

**Created**: 2026-12-12

**Status**: Draft, clarified 2026-12-12

**Target release**: 0.6.0 (roadmap F14; the third of the 0.6.0 features, after nine positions, spec 016, and shared
label defaults, spec 017)

**Input**: Roadmap F14 (decided 2026-12-12) and the ways in and out decided after the spec 017 live checks the same
day: Style and Preview becomes an ordinary window that can be moved anywhere, with a menu that chooses the display
whose Desktop it labels; Settings › Defaults gets an "Open Style and Preview…" button (since spec 019, "Switch to Style and Preview…"), the window gets "Use as
Defaults", and the app's Window menu gets an entry for it.

## Clarifications

### Session 2026-12-12

- Q: When the person switches Spaces on the chosen display while the window is open, does the window follow? → A:
  Yes. It appears on every Space and previews whichever Desktop is on screen, keeping the edits, so the preview and
  Apply never disagree (FR-016; SC-005).
- Q: What does the editor hotkey do while the window is open? → A: It chooses the next display in the window's menu
  and brings the window to the front, leaving the window where it is; the menu, not the window's place, says which
  display is labeled (FR-011). This replaces spec 014's "moves to the next display" for the editor.

### Session 2026-12-13 (maintainer, during the live checks)

- Q: Switching displays kept a label's text on a display it does not belong to; that felt wrong. What should a switch
  keep? → A: It depends on whether anything was edited. While the text and every option still equal what the window
  started with for its Desktop (that Desktop's label, or no text and the defaults), the person is browsing: another
  display, or another Desktop after a Space switch or a label set elsewhere, shows its own label and look. Once
  anything differs, the person is preparing a label: a switch keeps the text and every option, and the "Replaces"
  line says what Apply would overwrite. Going back to the starting values (typing a character and deleting it) is
  browsing again; it is a comparison, not a flag. Text carried in from the main window is an edit.

## Background

Style and Preview (the editor, spec 014 FR-004 to FR-009) opens only inside the main window, the panel under the
menu-bar item, or as a floating panel when the editor hotkey opens it. Either way it is tied to one display: the one
whose menu bar was clicked, or the active one. It closes when it loses the keyboard, and it cannot be reached from
Settings at all. The spec 017 live checks showed the gap: a person choosing defaults in Settings › Defaults has no way
to see them on a wallpaper, and no way to turn a label they like into their defaults.

This feature keeps everything the editor does (text, style, color, the nine positions, size, the live preview over
the Desktop's own wallpaper, the style samples, Apply, Cancel and Remove Label, and spec 017's rule that a relabel
keeps the label's options) and changes where it lives and how it is reached.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Keep Style and Preview open while I work (Priority: P1)

A person opens Style and Preview, moves it beside another window, clicks elsewhere to look at something, and comes
back to it. It is still there with their edits, like any other window.

**Why this priority**: every other story needs the window to exist; it is the change itself.

**Independent Test**: open Style and Preview from the main window; drag it to another part of the screen; click on
another app's window; click back on Style and Preview: it is where it was left and the edits are kept; Apply labels
the Desktop.

**Acceptance Scenarios**:

1. **Given** the main window is open, **When** the person chooses "Style and Preview…", **Then** Style and Preview
   opens as an ordinary window with a title bar, the main window closes, and the window holds the same contents and
   starting values as the editor does today (spec 014; spec 017).
2. **Given** Style and Preview is open, **When** the person clicks another window, **Then** it stays open with its
   edits, behind that window, and can be brought back by clicking it or by any way in (FR-010).
3. **Given** Style and Preview is open, **When** the person drags it anywhere, on any display, **Then** it stays
   where it is put and keeps labeling the display chosen in its menu (story 2).
4. **Given** edits in the window, **When** the person presses Apply (or Return), **Then** the label is applied as
   today and the window closes.
5. **Given** edits in the window, **When** the person presses Cancel, Escape or the close button, **Then** the window
   closes and nothing changes, with no confirmation.
6. **Given** the editor hotkey is set, **When** the person presses it, **Then** it opens this same window (FR-011).

---

### User Story 2 - Choose which display's Desktop it labels (Priority: P1)

A person with two displays opens Style and Preview on the laptop's screen, then wants to see how the same label looks
on the external display's wallpaper. They pick the other display from a menu at the top of the window; the preview
changes to that wallpaper and their edits stay.

**Why this priority**: once the window can be moved, which Desktop it labels can no longer follow from where it sits;
it has to be said, as System Settings › Displays does.

**Independent Test**: with two displays, open Style and Preview on display A; type a label and pick Halo, `top`;
choose display B in the menu: the preview shows B's wallpaper with the same edits, the window names the label it would
replace on B (if any), and Apply labels B's Desktop on screen, not A's.

**Acceptance Scenarios**:

1. **Given** two or more displays, **When** Style and Preview opens, **Then** a menu at the top of the window names
   the display it was opened for, and lists every connected display.
2. **Given** one display, **When** Style and Preview opens, **Then** the display's name is shown as text, not as a
   menu.
3. **Given** the window open for display A, **When** the person moves it onto display B, **Then** the menu still
   names A and Apply still labels A.
4. **Given** edits for display A, **When** the person chooses display B in the menu, **Then** the text and every
   option stay as edited, the preview and the style samples show B's current wallpaper, and the window says which
   label on B, if any, Apply would replace.
5. **Given** the window open for display B, **When** B is disconnected, **Then** the window switches to the display it
   is on, keeps the edits, and says in one sentence that B was disconnected.
6. **Given** a display with an alias, **When** the menu lists it, **Then** it shows the alias; a display without one
   shows its name as macOS shows it.

---

### User Story 3 - Go from my defaults to a preview and back (Priority: P2)

A person in Settings › Defaults wants to see what their defaults look like on their wallpaper. They press "Open Style
and Preview…"; the window opens for the display Settings is on. They adjust the label until it looks right and press
"Use as Defaults"; the Defaults pane shows the new choices.

**Why this priority**: it closes the gap found in the spec 017 live checks, but the window (stories 1 and 2) must
exist first.

**Independent Test**: in Settings › Defaults press "Switch to Style and Preview…": the window opens for the display
Settings is on (and Settings closes, spec 019). Choose Frosted, Dark, `center`, Large and press "Use as Defaults": Settings › Defaults, `dnm check` and
the Configuration pane show those four values; no label changed.

**Acceptance Scenarios**:

1. **Given** Settings › Defaults is open, **When** the person presses "Switch to Style and Preview…", **Then** Style and
   Preview opens (or, if open, comes to the front) for the display the Settings window is on.
2. **Given** Style and Preview is open, **When** the person presses "Use as Defaults", **Then** its style, text
   color, position and size are saved as the label defaults in one change, exactly as choosing them in the Defaults
   pane would (spec 017), and the window says so briefly; the text is not saved, and no label changes.
3. **Given** the window's four choices already equal the defaults, **When** the person looks at "Use as Defaults",
   **Then** it is turned off.
4. **Given** "Use as Defaults" was pressed, **When** the person goes back to Settings › Defaults, **Then** the pane
   shows the new choices without being reopened.

---

### User Story 4 - Find it from the menu bar (Priority: P3)

A person with Settings open looks in the app's Window menu, as in any Mac app, and finds Style and Preview there.

**Why this priority**: a standard, discoverable path; useful but not the main one.

**Independent Test**: open Settings; in the menu bar choose Window › Style and Preview…: the window opens for the
display Settings is on.

**Acceptance Scenarios**:

1. **Given** the app shows a menu bar (Settings, the welcome window or Style and Preview is open), **When** the person
   opens the Window menu, **Then** it has a "Style and Preview…" entry.
2. **Given** that entry, **When** the person chooses it, **Then** Style and Preview opens, or comes to the front if
   open, for the display of the app's frontmost window.

---

### Edge Cases

- **Opened again while open**: every way in brings the one window to the front; when the way in names a display (the
  main window, the Settings button, the Window menu), the menu changes to it and the edits are kept, as in story 2.
- **The label on the chosen display changes while the window is open** (from `dnm`, the main window or Undo): the
  edits are kept, or, with nothing edited, the window shows the new label (Session 2026-12-13); the "would replace"
  line and Remove Label follow the label now there.
- **The chosen display's Desktop changes** (the person switches Spaces on it while the window is open): the window
  follows onto the new Space, keeps the edits (or, with nothing edited, shows that Desktop's label), previews the new
  Desktop's wallpaper and names the label it would replace there (FR-016).
- **"Displays have separate Spaces" is off**: one Desktop spans every display, and the app labels the main display's
  wallpaper, as `dnm` does (spec 010); the window names the main display as text, not as a menu, and the editor
  hotkey only brings it to the front. *(Corrected in planning, 2026-12-12: the first draft said the menu still listed
  every display.)*
- **Two identical displays**: macOS gives them names that tell them apart; the menu shows those names. A live check
  records how macOS names them (FR-006).
- **The chosen display has an unsupported or unreadable wallpaper**: the window shows the existing message for it
  (spec 014, Editor messages) and turns Apply off; switching to another display clears it.
- **The store is newer than the app, or cannot be read**: Apply and "Use as Defaults" show the existing messages and
  change nothing.
- **"Use as Defaults" while Settings › Defaults is open with an unsaved color drag**: the last change wins; the pane
  shows what was saved.
- **The editor hotkey while the window is open**: it chooses the next display in the window's menu (left to right,
  wrapping) and brings the window to the front; the window does not move (FR-011).

## Requirements *(mandatory)*

### Functional Requirements

**The window**

- **FR-001**: Style and Preview MUST be an ordinary window with a title bar, which the person can move to any place on
  any display and which stays open when another window or app is in front.
- **FR-002**: There MUST be at most one Style and Preview window. Every way in (FR-010) opens it, or brings it to the
  front if it is open.
- **FR-003**: The window MUST keep every choice and behavior the editor has today (spec 014 FR-004 to FR-009, spec 016
  and spec 017): the text field, Style, Color, the nine positions, Size, the live preview, the style samples, Apply,
  Cancel, Remove Label, the messages, and the starting values (the label's own for a labeled Desktop, else the
  defaults).
- **FR-004**: Apply MUST label the chosen display's Desktop and close the window. Cancel, Escape and the close button
  MUST close it with no change and no confirmation. Losing the keyboard MUST NOT close it.
- **FR-005**: The window MUST open where it was last closed, if that place is still on a connected display; otherwise
  near the top of the display it is opened for.

**Choosing the display**

- **FR-006**: The window MUST name the display whose Desktop it labels: a menu listing every connected display when
  there are two or more and "Displays have separate Spaces" is on, plain text otherwise (one display, or the main
  display when Spaces span the displays). Each display is shown by its alias when it has one (the first, when it has
  several), else by its name as macOS shows it.
- **FR-007**: The menu MUST start on the display the window was opened for (FR-010) and MUST NOT change when the
  window is moved.
- **FR-008**: Choosing another display MUST keep the text and every option once anything was edited, and otherwise
  show that display's own label and look (Session 2026-12-13); either way it MUST show that display's current
  wallpaper in the preview and the style samples, and say which label on it, if any, Apply would replace. Remove
  Label MUST act on the chosen display.
- **FR-009**: If the chosen display is disconnected, the window MUST switch to the display it is on, keep the edits,
  and say in one sentence which display was disconnected.

- **FR-016**: The window MUST appear on every Space, and MUST follow a change of the chosen display's Desktop on
  screen: keep the edits, preview the new Desktop's wallpaper and name the label it would replace there, so Apply
  always labels the Desktop the preview shows.

**Ways in and out**

- **FR-010**: Style and Preview MUST open, for the display named, from:
  - the main window's "Style and Preview…", for the main window's display (the main window closes);
  - the editor hotkey, for the active display (spec 014 FR-014);
  - a "Switch to Style and Preview…" button in Settings › Defaults, for the display the Settings window is on
    (Settings then closes, spec 019 FR-004);
  - a "Style and Preview…" entry in the app's Window menu, for the display of the app's frontmost window.
- **FR-011**: The editor hotkey MUST open this window for the active display. While the window is open, it MUST
  choose the next display in the window's menu (left to right by position, wrapping), keep the edits, and bring the
  window to the front without moving it; with one display it only brings the window to the front. The main hotkey is
  unchanged.
- **FR-012**: The Window menu entry MUST be present whenever the app shows a menu bar. While Style and Preview is open
  the app MUST show its menu bar and Dock icon, as it does for Settings and the welcome window.
- **FR-013**: The window MUST offer "Use as Defaults", which saves its style, text color, position and size as the
  label defaults in one change, under the same rules as the Defaults pane (spec 017 FR-007, FR-010, FR-013): the text
  is not saved and no existing label changes. It MUST be turned off while the four choices equal the defaults in
  effect, and MUST confirm briefly in the window that the defaults were saved. An open Defaults pane MUST show the new
  choices.
- **FR-014**: Cancel MUST close the window and not reopen the main window (spec 014's "Cancel returns to the main
  window" no longer applies, since the window is separate). A way back to the main window is F15's, not this
  feature's.

**Documentation**

- **FR-015**: The README, spec 014 `contracts/app-ui.md` (Editor and hotkeys), `docs/app-and-cli.md` and the release
  notes MUST describe the window, the display menu and the three ways in, in the same commit as the change.

### Key Entities

- **Style and Preview window**: the one editor window; holds the edits (text and four options), the chosen display,
  and its last position on screen.
- **Chosen display**: the display whose Desktop on screen the window previews and labels; named by alias or by
  macOS's name.
- **Label defaults**: spec 017's four defaults in the label store; written by "Use as Defaults".

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: From Settings › Defaults, a person reaches a live preview of their defaults on their own wallpaper in
  one click.
- **SC-002**: A label designed in Style and Preview becomes the person's defaults in one click, and Settings,
  `dnm check` and the Configuration pane show the same four values afterwards.
- **SC-003**: With two displays, a person previews the same label on both wallpapers without retyping anything or
  moving the window.
- **SC-004**: The window survives switching to another app and back with every edit intact, in 100% of tries.
- **SC-005**: Apply never labels a display other than the one the window names.
- **SC-006**: Every label applied through the window is identical to one applied today with the same text and
  options (no change to labels themselves).

## Assumptions

- One window, not one per display: the display menu covers several displays, and one window keeps edits in one place.
- Closing the window discards the edits with no confirmation, as Cancel does today; nothing unapplied is kept for the
  next opening.
- The window remembers its place on screen (FR-005) but not its chosen display, which comes from the way in.
- Apply closes the window, as today; Undo stays in the main window (spec 014).
- "Use as Defaults" asks for no confirmation: the change is undone by choosing again or by Reset in Settings › Defaults.
- No new permission is needed: the window reads the same wallpapers through the same public interfaces as today.
- Out of scope: F15 (a more visible entry in the main window and a way back from Settings to the main window).
