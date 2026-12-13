# Research: Shared label defaults and a Defaults pane

**Feature**: [spec.md](spec.md) | **Plan**: [plan.md](plan.md) | **Date**: 2026-12-12

The spec has no open markers. These notes record the technical choices and what was read in the code to make them.

## R1. Where the defaults live

**Decision**: a new optional field `defaults` in the store's manifest (`Manifest`, `Model/Stamp.swift`), and
`Manifest.currentSchemaVersion` goes from 3 to 4 (spec FR-013).

**Rationale**: the manifest is already read and written under one lock in one atomic save (`Store.transaction`), and
the app already reacts to its changes (`StoreWatcher`, used by `PopoverPresenter`). A version 3 manifest needs no
migration code: `Manifest.init(from:)` already reads absent fields with `decodeIfPresent`, and every save stamps the
current version, so a version 3 store reads as "no defaults" and becomes version 4 at its first save. Read-only
commands keep working on it without writing.

Raising the version makes 0.5.x refuse a 0.6.0 store with its existing message, read from the 0.5.0 source: "The
stored data is format 4, newer than this tool understands (3). Update the tool. Nothing was changed." (exit 1), before
it decodes anything. Without the raise, 0.5.0 would decode the store, ignore `defaults`, and drop it at its next save
(its `transaction` re-encodes its own `Manifest`).

**Alternatives considered**: a separate `defaults.json` in the store folder. 0.5.0's housekeeping would leave it alone
(it only deletes files matching `<UUID>.dnm.<ext>`), but it needs its own lock, version and watching for four values,
and the maintainer does not need downgrades (spec Clarifications).

## R2. How a default is represented

**Decision**: `LabelDefaults` with four optional fields; `nil` means "not chosen" (the built-in one applies). Style and
text color hold a `Choice<Value>`: `.automatic` or `.fixed(Value)`, because "Automatic" is a choice a person can make
and must be told apart from "not chosen" (FR-014 reports the source). Position and size hold their value directly.
Encoded in the manifest as strings: `"automatic"` or the value's existing spelling (`halo`, `light`, `#RRGGBB`,
`center`, `large`); a field not chosen is absent. "Reset to built-in defaults" writes an empty `LabelDefaults` (the
field present, every entry absent), which is how the store tells "reset" from "never set" (R6).

**Rationale**: the existing spellings are already parsed by `LabelOptionParsing`, so the manifest, `dnm check --json`
and the command line spell every value the same way.

**Alternatives considered**: storing a resolved `LabelOptions` (where `nil` means automatic): it cannot say whether a
value was chosen or built in.

## R3. One place resolves the options

**Decision**: a new `OptionRequest` (what was typed: each option unspecified, automatic where it has an automatic
choice, or a value) replaces `LabelOptions` as the input of `DesktopLabeler.setLabel`. The core resolves it inside
`performSetLabel`, under the store lock, after reading the manifest and finding the label being replaced, in this
order, option by option:

1. the value typed;
2. on a relabel, the replaced label's own option, where an option recorded in `Label.automatic` stays automatic (the
   rule `QuickLabel`'s `LabelOptions(keeping:)` already applies in the app, moved to the core);
3. the store's default, if chosen;
4. the built-in default (automatic style and color, `bottom-left`, `medium`).

The result is the existing `LabelOptions`, so the renderer, `ReuseKey`, `ShowLabel` and the stored `Label` are
unchanged. The reuse key is made from the resolved options, so two requests that resolve alike reuse one image.

**Rationale**: one rule for `dnm`, the main window and the editor (SC-001), applied where the store is already locked,
so a change of defaults cannot interleave with a label (spec edge case). The app's `QuickLabel` passes an empty
request and lets the core decide, instead of computing options itself; the editor passes every option explicitly, as
today.

**Alternatives considered**: resolving in each caller (`SetCommand`, `QuickLabel`, `EditorDraft`): three copies of the
rule, and the defaults would be read outside the lock.

## R4. `automatic` on the command line

**Decision**: `--style` accepts `automatic` besides `plain`, `halo`, `frosted`; `--color` accepts `automatic` besides
`light`, `dark`, `#RRGGBB`; both case-insensitive, like the other values. Completions offer `automatic` first. The
error for an unknown value lists `automatic` first.

**Rationale**: FR-006: a script must be able to override a default of Frosted back to the automatic choice.

## R5. A defaults entry that cannot be read (FR-012)

**Decision**: `LabelDefaults` decodes each entry on its own; an entry that does not parse (a misspelled value, a wrong
type) is treated as not chosen and noted in a transient `unreadable` set (not encoded). `Manifest` decodes `defaults`
with `try?`, so a malformed `defaults` object never makes the manifest unreadable. `dnm check` reports unreadable
entries (contracts/cli.md). The next save writes only the readable entries, which repairs the record.

**Rationale**: labels are never refused because of a default, and the stored labels are never at risk.

## R6. Carrying the 0.5.x app defaults over once (FR-008)

**Decision**: when the app starts, if the store's manifest has no `defaults` field at all and the app's preferences
hold any of `defaultLook`, `defaultColor`, `defaultPosition`, `defaultSize` (spec 014 contracts/app-settings.md), the
app writes them into the store in one transaction and, after it succeeds, removes the four keys. It does this only
for the store at its normal location: never when `DNM_STORE_DIR` is set, so a throwaway store never receives the
person's real defaults (SC-006), and the keys stay for the real store. A stored value of `automatic` becomes
`.automatic` (chosen); a key that is absent stays not chosen.

**Rationale**: once and only once (the keys are gone afterwards), no action from the person (SC-005), and safe for
live tests.

## R7. The app

**Decision**:
- `SettingsPane` (`Main/MainWindowModel.swift`) gains `.defaults` after `.general`; the New Labels section and the four
  `default*` properties leave `AppSettings` and `SettingsWindowView`'s General pane.
- A `LabelDefaultsModel` (app, `@Observable`) reads and writes `LabelDefaults` through the core's store, and reloads
  when the store changes (the existing `StoreWatcher`). Every change is one store transaction.
- The Defaults pane: a note at the top ("Used for new labels, in the app and by dnm."); Style as a four-segment control
  (Automatic, Plain, Halo, Frosted: the editor's wallpaper chips need a Desktop, which Settings has not); Color as the
  editor's segmented control with a color well for Custom; Position as the editor's `PositionGrid`; Size as the
  editor's segmented control; "Reset to built-in defaults" at the bottom, off when nothing is chosen.
- The editor opens an unlabeled Desktop on the store's defaults resolved to `LabelOptions` (built-in where not
  chosen); `QuickLabel` passes an empty `OptionRequest` (R3).

**Rationale**: the pane reuses the editor's controls, so "mirrors Style and Preview" holds by construction.

## R8. Showing the defaults (FR-014)

**Decision**: `dnm check` gains an item "Label defaults" (state `info`) after "Aliases", whose detail names the four
values, for example `halo style, automatic text color, center, medium`; unreadable entries are named in it.
`dnm check --json` gains a top-level `defaults` object with one string per option, besides the item. *(Amended
2026-12-12: the source of each value, "chosen in the app" or "built in", was dropped at the maintainer's request.)* The app's
Configuration pane shows the same four lines, read-only.

**Rationale**: the text item fits the existing report; the JSON object lets a script read the values without parsing
prose.

## R9. Consequences of the version raise

- Spec 016 FR-012 ("the store's version MUST NOT be raised") is annotated as superseded by spec 017 FR-013.
- The `StoreTests` case added in spec 016 that asserts version 3 is updated to 4.
- The 0.6.0 release notes' Known gaps entry changes: 0.5.x refuses any 0.6.0 store with the "newer" message; the way
  back (remove every label with 0.6.0, delete the data folder, install 0.5.x) is unchanged.
- `dnm about` and the docs that name the store format are checked for the number.

## R10. Tests

- Core: the resolution order (R3) as a table over typed, relabel and defaults; automatic kept on relabel; the reuse key
  from resolved options; `LabelDefaults` encoding and lenient decoding (R5); a version 3 manifest read and saved as 4;
  a version 5 manifest refused.
- `dnm` contract tests: `set` with defaults in a temporary store; `--style automatic` and `--color automatic`; relabel
  keeps options; `set --help` wording; `check` text and `--json` with chosen, built-in and unreadable defaults.
- App: `LabelDefaultsModel` reads, writes, resets and reloads; the carry-over runs once, removes the keys, and never
  runs with `DNM_STORE_DIR`; `QuickLabel` on an unlabeled Desktop produces the same label as `setLabel` with an empty
  request (SC-001); the editor opens on the defaults.
- Live (quickstart): the Defaults pane, a main-window label and `dnm set` agree; upgrade from a 0.5.0 store and
  preferences; 0.5.0 refuses the upgraded store with the "newer" message.
