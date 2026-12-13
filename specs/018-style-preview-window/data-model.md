# Data Model: Style and Preview in its own window

No change to the label store's format. Everything here lives in memory, except the window's frame.

## EditorDraft (changed)

The edits of the one Style and Preview window.

| Field | Meaning | Changes when |
|---|---|---|
| `display` | The chosen display (was fixed at creation) | `switchDisplay(to:currentLabel:)` |
| `currentLabel` | The label on the chosen display's Desktop on screen, if any | `switchDisplay`, `reload(currentLabel:)` |
| `text`, `style`, `color`, `position`, `size` | The edits | only by the person; never by a switch or reload |
| `state` | `loading`, `ready`, `invalid`, `applying`, `removing`, `unsupported`, `closed` (unchanged set) | a switch or reload goes to `loading` until the preview arrives |
| `notice` | One sentence above the preview: "<name> was disconnected." | set by the fallback; cleared by the next edit |
| `replaces` | Derived: "Replaces ‘<label>’." when `currentLabel` is set | with `currentLabel` |

Rules:
- A switch or reload MUST NOT change the five edit fields once any differs from the draft's start (`Start`: the
  Desktop's label, or no text and the defaults); while all equal it (`isUntouched`), they take the new Desktop's start
  (spec FR-008, FR-016, Session 2026-12-13).
- The starting values are set once, when the window opens empty: the label's own options, else the defaults
  (spec 017). A later switch to a labeled display does not load that label's options.
- Apply and Remove call their action with `display` as it is at the moment they are pressed (SC-005).

## EditorDisplays (new)

What the header shows, computed from the connected displays, the aliases and the separate-Spaces setting.

| Field | Meaning |
|---|---|
| `entries` | `[(display, title)]`, left to right by frame; `title` is the first active alias, else the display's name |
| `isMenu` | `entries.count >= 2 && separateSpaces` |
| `target(for:)` | The display a request resolves to: the request when listed and Spaces are separate; else the main display (spec 010) |
| `next(after:)` | The next entry, wrapping; nil when `isMenu` is false (FR-011) |
| `fallback(goneTitle:windowDisplay:)` | When the chosen display is not listed: the window's display, else the main display, with the notice; no notice when the display is still connected (Desktops span the displays and the main one changed) |

## LabelDefaultsModel (changed)

| Member | Meaning |
|---|---|
| `setAll(style:textColor:position:size:)` | Writes the four defaults in one store transaction (spec 017 FR-013) |
| `matches(style:textColor:position:size:)` | True when the four equal the defaults in effect; turns "Use as Defaults" off |

## Window frame

The top-left corner, kept under `styleAndPreviewTopLeft` in the app's own preferences. Used only if its top-left lies
on a connected screen's visible frame (spec FR-005).
