# Unreleased

<!--
Add a bullet below in the same commit as any change a dnm user would notice or want: the test for every
line is whether a reader cares. Known limitations go under a "## Known gaps

- **Going back to an older version.** This version keeps your defaults with your labels, so version 0.5 and earlier
  cannot read your labels after this version has saved them once: every command says the stored data is "newer than
  this tool understands" and changes nothing. To go back, start fresh: with this version, remove every label
  (`dnm remove` on each labeled Desktop), which puts your own wallpapers back; then delete the data folder that
  `dnm about` names (your display aliases and defaults go with it); then install the older version.
