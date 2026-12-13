# Quickstart: validating spec 019

Run the automated checks of spec 018's quickstart (build, test, lint, dead code). Live checks follow spec 018's
"Before" and "After" (Index.plist backup, throwaway `DNM_STORE_DIR`, `dnm remove` afterwards).

1. **The rows.** In Settings › Defaults choose Frosted, Light, Top, Large. Open the main window on an unlabeled
   Desktop: above the field a form: "Display", "Label: None", "Format: Frosted, light text, large"; under
   it a row of buttons with "Style and Preview…" on the right; no "Style and
   Preview…" row among the actions. Label it "Mail" with halo (`dnm set Mail --style halo`): reopened, the line reads
   "Halo, light text, large".
2. **Carried text.** Type "Inbox" in the field and press "Style and Preview…": the window opens with "Inbox". Close it.
   With the field untouched, it opens with "Mail".
3. **The Window menu.** Open Settings: the Window menu has "Style and Preview…" and "Settings…", no "Main Window".
   Window › Style and Preview… opens it for Settings' display and Settings stays open; so does the editor hotkey.
   Close it; Settings › Defaults › "Switch to Style and Preview…" opens it and Settings closes. With edits in Style
   and Preview, Window › Settings… opens Settings and the edits stay.

## Results

2026-12-13, `0.6.0 build 105 · 9e8c889`, with spec 018's checks. Steps 1 to 3: pass (maintainer). The main window's
layout, the Undo row and the Window menu were reworked during the checks; the decisions are in the spec's Session
2026-12-13.
