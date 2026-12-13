# Feature Specification: A visible way into Style and Preview, and the Window menu

**Feature Branch**: `019-main-window-style-entry`

**Feature Directory**: `specs/019-main-window-style-entry`

**Created**: 2026-12-12

**Status**: Draft, decided by the agent while the maintainer was away (2026-12-12); for the maintainer's review

**Target release**: 0.6.0 (roadmap F15; the last of the 0.6.0 features, after specs 016, 017 and 018)

**Input**: Roadmap F15: "A more visible way into Style and Preview from the main window", with the idea of
2026-12-12 to weigh: a way back from Settings to the main window, either a Window menu entry beside Style and Preview
or, less standard, a button at the foot of the Settings sidebar under About; the spec must say where the main window
opens when the menu-bar item is hidden. The maintainer asked the agent to make the best choices while away.

## Background

The main window (spec 014) offers Style and Preview as one row among Remove Label, Undo, Settings and Quit, styled
like a menu item. Nothing in the window says what a label typed in its field will look like, so a person has no
reason to look for Style and Preview until a label comes out wrong. Text typed in the field is also lost on the way:
"Style and Preview…" opens with the Desktop's label or an empty field.

Since spec 018, Style and Preview is a window of its own with four ways in, and the app has a Window menu. The main
window has no way in from that menu, so once in Settings the only way back is the menu-bar item or the main hotkey.

## Clarifications

### Session 2026-12-12 (agent, for the maintainer's review)

- Q: How should the main window make Style and Preview more visible? → A: A line under the field says how the label
  will look ("Frosted, light text, top, large"), with a "Style and Preview…" button beside it; the menu-like row goes. It
  shows the label's own look on a labeled Desktop (new text keeps it, spec 017) and the defaults otherwise. Showing
  the look answers "what will I get?" where the question arises, and puts the button where the answer is.
- Q: Does typed text carry into Style and Preview? → A: Yes, when the window opens fresh; when it is already open,
  its own edits are kept (spec 018 FR-002).
- Q: How does a person get back from Settings to the main window? → A: A "Main Window" entry in the Window menu, above
  "Style and Preview". The sidebar button is not built: it is not a standard place for an action, and the Window menu
  answers the need in the standard one. *(For review: the maintainer called the sidebar button worth the thought.)*
- Q: Where does the main window open from the Window menu when the item is hidden or on another display? → A: As the
  main hotkey opens it (spec 014 FR-014): for the display of the app's frontmost window, under the item when the item
  is shown on that display, else as a floating panel near the top of that display.

### Session 2026-12-13 (maintainer, during the live checks)

- The top of the main window becomes three rows in body text, for the display, the label ("None" when there is
  none) and the format (layout below). The format line moves above the field,
  since it describes the Desktop's label, and leaves out the position, which the Desktop itself shows; the label's
  style, color and size are not obvious from looking, so the line is worth having.
- A value too long for its row is cut at the end with an ellipsis; before cutting, it may run up to 8 points into the
  window's margin, so an ellipsis never replaces a letter or two that would fit. A cut value shows in full as a
  tooltip; a whole one has no tooltip (the Finder's convention). The format wraps instead.
- The rows read as a form, as in Get Info: titles "Display", "Label" and "Format", secondary and right-aligned in a
  column, values left-aligned beside them. The first layout (titles left, values right-aligned) made the eye search
  across each row for its value.
- "Remove Label" is a button, not a menu-like row. It sits in one row with "Style and Preview…" (right), between two
  separators. While Undo is offered it has its own row above: "Undo label change" or "Undo remove label" on the left,
  an "Undo" button on the right, edged in faint red because it lasts only 60 seconds (its tooltip says so).
- The Undo row goes by itself when its time is up, a second before the store's 60 seconds end, so the button is never
  shown when a press would be refused ("Cannot undo: there is nothing to undo…", seen in the live check). An Undo
  pressed before then goes ahead.
- The Window menu holds the app's windows, "Style and Preview…" and "Settings…", and no "Main Window". The menu bar
  only shows while one of those windows is open, and the menu-bar panel is opened from the item and the hotkeys; from
  the Window menu it was out of place. This replaces the "Main Window" entry decided on 2026-12-12 and, briefly, the
  rule that it closed Settings.
- The Window menu closes nothing: "Style and Preview…" and "Settings…" open their window or bring it forward and leave
  the other as it is, as Window-menu items do in any Mac app. (This replaces, the same day, a rule that going to Style
  and Preview closed Settings.)
- The Defaults pane's button reads "Switch to Style and Preview…" and closes Settings after opening the window for
  Settings' display: the word says what happens. It keeps the ellipsis so every way into the window reads alike.
- The editor hotkey acts like the Window menu, not like "Switch to": it opens Style and Preview (or steps to the next
  display when it is open) and leaves Settings open. It works from anywhere, often with Settings out of sight, where
  closing a window would go unnoticed; and it keeps the hotkey table of spec 018 unchanged. The one window it
  replaces is still the main window, which is a passing panel.
- The menu item reads "Style and Preview…", with an ellipsis, as the main window's button does: Apple's Human Interface
  Guidelines (Menus) append one when an action needs more input before it completes, and a label is applied only after
  the person types and presses Apply. The window's own title has none.
- Beside the Undo button, the seconds left until it goes, quiet: small gray text ("42 s") with digits of one width,
  read by VoiceOver on request and never announced. A countdown in the description was weighed and declined: a number
  ticking in the text pulls the eye and turns a safety net into a race.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - See how my label will look, and change it (Priority: P1)

A person opens the main window, sees "Format: Frosted, light text, large" above the field, decides they want it elsewhere,
types the text, and presses "Style and Preview…": the window opens with their text already in it.

**Independent Test**: with defaults Frosted, Light, `top`, Large and an unlabeled Desktop, open the main window: the
Format row reads "Frosted, light text, large". Type "Mail" and press "Style and Preview…": the window opens with "Mail".

**Acceptance Scenarios**:

1. **Given** an unlabeled Desktop, **When** the main window opens, **Then** the Format row above the field names the
   style, text color and size the defaults give, and "Style and Preview…" is a button under the field.
2. **Given** a labeled Desktop, **When** the main window opens, **Then** the Format row names that label's look, which new
   text keeps.
3. **Given** text typed in the field, **When** the person presses "Style and Preview…" and the window is not open,
   **Then** it opens with that text; with the field untouched, it opens as before (the label's text, or empty).
4. **Given** the Style and Preview window is open with edits, **When** the person presses "Style and Preview…" in the
   main window, **Then** the window comes forward for this display and keeps its own edits.

---

### User Story 2 - Move between Settings and Style and Preview (Priority: P2)

A person in Settings wants to label a Desktop. Window › Style and Preview… opens it beside Settings; Settings ›
Defaults › "Switch to Style and Preview…" opens it and closes Settings. From Style and Preview, Window › Settings…
opens Settings beside it.

**Independent Test**: open Settings; choose Window › Style and Preview…: it opens for the display Settings is on and
Settings stays open. Close it, press Defaults › "Switch to Style and Preview…": it opens and Settings closes. Choose
Window › Settings…: Settings opens and Style and Preview stays open with its edits.

**Acceptance Scenarios**:

1. **Given** the app shows its menu bar, **When** the person opens the Window menu, **Then** it has "Style and
   Preview…" and "Settings…", and no "Main Window".
2. **Given** Settings is open, **When** the person chooses Window › Style and Preview… or presses the editor hotkey,
   **Then** Style and Preview opens (or comes forward) and Settings stays open.
3. **Given** Settings › Defaults is open, **When** the person presses "Switch to Style and Preview…", **Then** Style
   and Preview opens for Settings' display and Settings closes.
4. **Given** Style and Preview is open with edits, **When** the person chooses Window › Settings…, **Then** Settings
   opens and Style and Preview stays open with its edits.

### Edge Cases

- **Automatic choices**: a style chosen automatically reads "Automatic style"; a color, "automatic text color".
- **A custom color** reads as its `#RRGGBB` value.
- **The defaults cannot be read**: the line shows the built-in ones (spec 017 FR-012).
- **Text that is invalid** (too long) still carries into Style and Preview, which shows its own message.

## Requirements *(mandatory)*

- **FR-001**: Above the label field the main window MUST show three form rows, a right-aligned title and a
  left-aligned value: "Display", "Label" ("None") and "Format", which names the style, text color and size Apply would use (not the
  position): the Desktop's label's own on a labeled Desktop, else the defaults in effect. Automatic choices read
  "Automatic style" and "automatic text color". Long values follow the Session 2026-12-13 rule (ellipsis, tooltip).
- **FR-002**: Under the field, between separators, one row MUST hold "Remove Label" (labeled Desktop) on the left and
  "Style and Preview…" on the right, both buttons; while Undo is offered, a row above it MUST say what it undoes, with
  an "Undo" button marked as time-limited. The "Style and Preview…" row among the window's actions MUST be removed.
- **FR-003**: Text typed in the main window's field (different from the label's own) MUST be carried into Style and
  Preview when it opens fresh, by the button or by the editor hotkey; an open window keeps its edits.
- **FR-004**: The Window menu MUST have "Style and Preview…" and "Settings…" (Session 2026-12-13), and no entry for
  the menu-bar panel; neither item closes a window. Settings › Defaults' button MUST read "Switch to Style and
  Preview…" and MUST close Settings after opening Style and Preview for Settings' display. The editor hotkey MUST
  leave Settings open.
- **FR-005**: README, spec 014 `contracts/app-ui.md` (Main window), spec 018 `contracts/app-ui.md` (Menu bar) and the
  release notes MUST describe the change.

## Success Criteria *(mandatory)*

- **SC-001**: A person can tell how a quick label will look without opening anything.
- **SC-002**: From the main window to Style and Preview with typed text kept takes one click.
- **SC-003**: Between Settings and Style and Preview takes one menu choice either way, and no edits are lost.

## Assumptions

- The look line is text, not a picture: a picture of the label belongs to Style and Preview.
- Out of scope: the Settings sidebar button (see Clarifications), and any way to the menu-bar panel other than the
  item and the hotkeys.
