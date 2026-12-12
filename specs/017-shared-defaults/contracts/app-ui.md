# Contract delta: the app and shared defaults

Amends `specs/014-menu-bar-app/contracts/app-ui.md` (§Settings window: sidebar, General, Configuration; §Editor;
§Main window) and `specs/014-menu-bar-app/contracts/app-settings.md` (the four `default*` keys). Those files are edited
in the same change; this file records the delta.

## Settings sidebar

In order (a gap between groups): General, Defaults, Clean Up; Configuration, Displays, Labels; About.

## Settings › Defaults (new)

Top to bottom:

1. A note: "Used for new labels, in the app and by dnm. A label that gets new text keeps its own look."
2. **Style**: a segmented control: Automatic, Plain, Halo, Frosted.
3. **Color**: the editor's segmented control (Automatic, Light, Dark, Custom); Custom shows a color well.
4. **Position**: the editor's three-by-three grid, with the same accessible names and selected trait (spec 016).
5. **Size**: the editor's segmented control: Small, Medium, Large.
6. **Reset to built-in defaults**: a button; sets every choice to the built-in one (Automatic, Automatic, Bottom left,
   Medium) and stores them as not chosen. Off when nothing is chosen.

- Each change is saved at once, in the label store in use (with `DNM_STORE_DIR`, that store); there is no Save button.
- A choice shows the stored value; a choice not stored shows the built-in value.
- The pane updates when the store changes underneath it.
- An unreadable stored entry shows the built-in value; choosing a value replaces the entry.

## Settings › General

The New Labels section (Style, Color, Position, Size) is removed. System and Hotkeys are unchanged.

## Settings › Configuration

Under This Mac, a "Label defaults" group lists Style, Color, Position and Size, each with its value and "chosen" or
"built in", read-only, matching `dnm check` (contracts/cli.md). It has a "Change…" link that opens the Defaults pane.

## Style and Preview

- An unlabeled Desktop: opens on the stored defaults (built-in where not chosen).
- A labeled Desktop: opens on the label's own options (unchanged).
- Apply sends every option explicitly, as today.

## Main window field

- An unlabeled Desktop: the label takes the stored defaults, resolved by the core exactly as `dnm set <text>` with no
  options would (SC-001).
- A labeled Desktop: new text keeps the label's options (unchanged; now the core's rule, shared with `dnm`).

## App preferences

The keys `defaultLook`, `defaultColor`, `defaultPosition` and `defaultSize` are removed from app-settings.md. On the
first start of 0.6.0 with the store at its normal location, if the store has never held defaults, any of these keys
present are copied into the store and then deleted; with `DNM_STORE_DIR` set nothing is copied or deleted (research
R6).
