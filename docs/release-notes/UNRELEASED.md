# Unreleased

<!--
Add a bullet below in the same commit as any change a dnm user would notice or want: the test for every
line is whether a reader cares. Known limitations go under a "## Known gaps" heading. At release,
scripts/compose-release-notes.sh builds <version>.md from this file; this comment and the heading above are
dropped (the same process as the sibling project).
-->

- **Labels can sit halfway up the screen.** Three new positions complete a three-by-three grid: `left`, `center` and
  `right`, in Style and Preview's position grid, in Settings for new labels, and with `dnm set --position center`.
  The middle row sits halfway between the menu bar and the Dock. The six positions you already use are unchanged,
  and `bottom-left` is still the default.
- **Your defaults for new labels, in one place, for the app and `dnm` alike.** Settings has a new Defaults pane with
  every choice Style and Preview offers: style, color (including a custom color), all nine positions and size, and
  "Reset to built-in defaults". It replaces the New Labels section of General; choices you made there are carried
  over. The main window and Style and Preview use them for a Desktop with no label, and so does `dnm set` for any
  option you leave out.
- **New text keeps a label's look.** Changing a label's text, in the app or with `dnm set`, keeps its style, color,
  position and size unless you name a new one. Before, `dnm set` reset what you left out.
- **For scripts.** `dnm set` now fills an option you leave out from the Desktop's current label, else from your
  defaults, so the same command can place a label differently on another Mac or Desktop. A script that must place a
  label the same way everywhere should name every option. `--style automatic` and `--color automatic` ask for the
  automatic choice whatever your defaults say.
- **Style and Preview has its own window.** Move it anywhere, click into another app and come back: it stays open with
  your edits, on every Desktop, and follows the Desktop on screen. With several displays, a menu at its top chooses
  which display's Desktop it labels, so you can try a label on each wallpaper without retyping it. Open it from the
  main window as before, from Settings › Defaults ("Switch to Style and Preview…"), or from the new Window menu while
  Settings is open. "Use as Defaults" saves the label's style, color, position and size as your defaults. Its
  shortcut, when the window is open, now chooses the next display in the menu instead of moving the window.
- **A clearer main window.** It names the current display and label, and the label's format (for example "Frosted,
  light text, large"), so you know what you will get before you apply. Remove Label and Style and Preview are
  buttons, Undo has a row of its own while it lasts, and text you typed comes along into Style and Preview.
- **A menu bar while a window is open.** With Settings or Style and Preview open, the app has the usual menus: the
  app menu, Edit (so copy, paste and select all work in its fields) and Window, which moves between Style and
  Preview and Settings.
- **See which defaults are in effect.** `dnm check` lists them, `dnm check --json` has them as a `defaults` object,
  and Settings › Configuration shows them too.
- **About shows the version as `dnm --version` does.** Settings › About now shows "Version 0.6.0 build" and the build
  number, the form used everywhere else, instead of the number in parentheses.

## Known gaps

- **Going back to an older version.** This version keeps your defaults with your labels, so version 0.5 and earlier
  cannot read your labels after this version has saved them once: every command says the stored data is "newer than
  this tool understands" and changes nothing. To go back, start fresh: with this version, remove every label
  (`dnm remove` on each labeled Desktop), which puts your own wallpapers back; then delete the data folder that
  `dnm about` names (your display aliases and defaults go with it); then install the older version.
