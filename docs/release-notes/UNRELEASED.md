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

## Known gaps

- **Going back to an older version.** Once any label uses `left`, `center` or `right`, version 0.5 and earlier cannot
  read your labels: every command reports the stored data as damaged and changes nothing. To go back, start fresh:
  with this version, remove every label (`dnm remove` on each labeled Desktop), which puts your own wallpapers back;
  then delete the data folder that `dnm about` names (your display aliases go with it); then install the older
  version.
