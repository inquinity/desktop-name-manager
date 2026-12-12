# Data Model: Shared label defaults

**Feature**: [spec.md](spec.md) | **Research**: [research.md](research.md)

## Choice

An option that has an automatic choice (style, text color): either `automatic` or a fixed value.

| Case | Encoded as |
|---|---|
| `automatic` | `"automatic"` |
| `fixed(Look)` | `"plain"`, `"halo"`, `"frosted"` |
| `fixed(TextColor)` | `"light"`, `"dark"`, `"#RRGGBB"` (uppercase hex, as `dnm show` prints) |

## OptionRequest

What one labeling asked for. Each option is unspecified (left out) or given.

| Field | Type | Unspecified means |
|---|---|---|
| style | `Choice<Look>?` | resolved by the rule below |
| textColor | `Choice<TextColor>?` | resolved by the rule below |
| position | `Position?` | resolved by the rule below |
| size | `Size?` | resolved by the rule below |

`dnm set` builds it from the options typed. The editor gives every field. The main window's field gives none.

**Resolution** (core, under the store lock; research R3), for each option:

1. given in the request → that;
2. else, on a relabel → the replaced label's option; a style or text color recorded as automatic in the old label
   (`Label.automatic`) stays automatic and is picked again for the new text;
3. else, the stored default if chosen;
4. else, the built-in default: style automatic, text color automatic, `bottom-left`, `medium`.

The result is the existing `LabelOptions` (where `nil` style or text color means automatic). A resolved `Label` records
in `automatic` the options that came out automatic, as today.

## LabelDefaults

The person's defaults for new labels, one per label store, shared by the app and `dnm`.

| Field | Type | Absent means |
|---|---|---|
| style | `Choice<Look>` | not chosen: built in (automatic) |
| textColor | `Choice<TextColor>` | not chosen: built in (automatic) |
| position | `Position` (nine values, spec 016) | not chosen: built in (`bottom-left`) |
| size | `Size` | not chosen: built in (`medium`) |
| unreadable | set of field names | transient, never encoded: entries present but not parseable (FR-012) |

Rules:
- Each field is decoded on its own; one that fails is not chosen and is listed in `unreadable` (research R5).
- Choosing "Automatic" in the pane stores `"automatic"` (chosen). "Reset to built-in defaults" stores an object with
  no entries.
- The source of an option, as reported by `dnm check` and the Configuration pane, is `app` when its field is present
  and readable, else `built-in`.

## Manifest (format 4)

Format 3 plus one optional field:

```json
{
  "schemaVersion": 4,
  "stamps": [ ... ],
  "changes": [ ... ],
  "aliases": [ ... ],
  "maintenance": { ... },
  "defaults": { "style": "frosted", "textColor": "automatic", "position": "center", "size": "large" }
}
```

| State of `defaults` | Meaning |
|---|---|
| absent | never set: the one-time carry-over from the app's 0.5.x preferences may run (R6) |
| `{}` | set, then reset: every option built in; no carry-over |
| object with entries | those options chosen |
| not an object, or unparseable as a whole | read as set but empty (every option built in, no carry-over); reported by `dnm check`; written as `{}` at the next save |

**Transitions**:
- Format 3 store → read with `defaults` absent → saved as format 4 at the first write (no separate migration step).
- Format 4 store → read by 0.5.x → refused before decoding: "The stored data is format 4, newer than this tool
  understands (3). Update the tool. Nothing was changed." (exit 1).
- Format above 4 → refused by 0.6.0 the same way.

## App preferences (removed keys)

`defaultLook`, `defaultColor`, `defaultPosition`, `defaultSize` (spec 014 contracts/app-settings.md) are read once for
the carry-over and then removed. Nothing else reads them. The other preferences (login item, menu bar, hotkeys) are
unchanged.
