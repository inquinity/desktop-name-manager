# Unreleased

<!--
Add a bullet below in the same commit as any change a user would notice: the test for every line is
whether a reader cares. Reader value only, not internal housekeeping and not what was declined. At release,
scripts/compose-release-notes.sh builds <version>.md from this file; this comment and the heading above
are dropped.
-->

- Dev builds: builds ahead of each release are now published as pre-releases and installed through their own cask, `desktop-name-manager@dev`, which follows whichever is newer, the latest dev build or the latest release. See "Dev builds" in the README.
