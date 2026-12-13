# Roadmap

Where Desktop Name Manager is going, in build order. Each feature gets its own Spec Kit specification in
`specs/` (specify, clarify, plan, tasks, implement); the specification is the source of truth once it
exists. Ideas with no place in the order yet are in [docs/backlog.md](docs/backlog.md).

## Major milestones

The features in build order. Each milestone is reached when its feature is done; **M1 is the MVP** and
**M5 is version 1.0.0, feature complete** (the official release). M6 comes after 1.0.0.

| Milestone | Feature | Specification | Status |
|---|---|---|---|
| **M1 (MVP)** | Labels and the `dnm` command-line tool | [specs/001-labels-and-cli](specs/001-labels-and-cli/) | **Released as 0.1.0 (build 1), 2026-10-07**: notarized, in the unlisted `desktop-name-manager` cask. Installed and checked on macOS 26 and 27; in daily use. The Intel refusal check remains. **0.1.1 (build 2)** and **0.1.2 (build 3)** released 2026-10-09 with display aliases (F2) and shell completions (F1); **0.2.0 (build 4)** released 2026-10-10 with the display as a positional argument (F8); **0.2.1 (build 5)** released 2026-11-03 with label reuse and `dnm cleanup` (F4, stage 1); **0.2.2 (build 12)** released 2026-11-09 with several displays in one command (F3) |
| M2 | The menu-bar app and label editor | [specs/014-menu-bar-app](specs/014-menu-bar-app/) | Specified, clarified and planned 2026-11-12; prototypes next. Target 0.4.0 |
| M3 | Quick View: see every label, switch to one | not written | Notes only |
| M4 | Desktop groups, display roles and sites (home and work monitors) | not written | Notes only |
| **M5 (1.0.0)** | Packaging and release: signed, notarized, Homebrew cask | [specs/005-packaging-and-release](specs/005-packaging-and-release/) | Draft, not clarified. Its first stage (a notarized build in an unlisted cask) is part of M1 |
| M6 | Live and dynamic wallpapers | not written | Idea only |

### M1. Labels and the `dnm` command-line tool

Label the Desktop on screen or any Desktop by number (`--desktop`), remove, undo, show, list, prune,
`about` and `check`. Public macOS interfaces only; labeling needs no permission, `--desktop` needs
Accessibility as an explicit opt-in.

Open: the full quickstart on both macOS versions (T070), the CI workflow (T006), the independent and
security reviews (T091, T072), and confirming the measured `--desktop` timings
([docs/research/timings.md](docs/research/timings.md)).

### M2. The menu-bar app and label editor

A menu-bar app over the same core library: a popover editor with live preview and style, position, size
and color choices; the current Desktop's label in the menu bar (icon, icon and label, or hidden); an
optional hotkey; an About window (the same content as `dnm about`) and Help > Configuration (the same as
`dnm check`).

### M3. Quick View

See every labeled Desktop and pick one to switch there. Public interfaces cannot list Desktops, so the
specification must settle what Quick View can show without private interfaces (the constitution allows
none in the product).

### M4. Desktop groups, display roles and sites

Groups of Desktops across monitors (one Desktop per monitor; a Desktop can be in several groups), and
matching home and work monitor setups so Desktops return to where they belong after a monitor change.
macOS keeps Desktops per display arrangement (known issue KI-2), which this feature has to work with.

### M5. Packaging and release

A release procedure that builds, signs with the Developer ID, notarizes and publishes to GitHub Releases,
with a cask in the `inquinity/homebrew-tap` tap. It comes in two stages:

- **MVP stage (part of M1):** the command-line tool, notarized, in an **unlisted** cask under a quiet name (spec 005
  User Stories 1 and 2), so it installs with one `brew install`.
- **Official release, 1.0.0 (M5):** the cask listed in the tap's README, with every release gate of the
  constitution met, and later a submission to Homebrew itself. The app (M2) joins it.

### M6. Live and dynamic wallpapers

Labels on dynamic, aerial and shuffling wallpapers, which `dnm` refuses today (exit 3).

### Feature map

Features smaller than a milestone and the milestones themselves (in bold), in release order, with the
release each is planned for. A feature gets a specification (or an amendment to an existing one) before it
is built. "Not set" means it has no release yet; its place in the order is the current plan.

| Description | Feature | Target release |
|---|---|---|
| **Labels and the `dnm` command-line tool, the MVP** ([M1](#m1-labels-and-the-dnm-command-line-tool)) | **M1** | 0.1.0 (released 2026-10-07) |
| Display aliases: short names for displays, tied to the display's identity ([specs/006-display-aliases](specs/006-display-aliases/)). Comes before F1 | F2 | 0.1.1 (released 2026-10-09) |
| Shell completions for bash and zsh: every command and option, with display names and aliases (F2) offered live for `--display` (as git offers branch names) and the fixed values of `--style`, `--color`, `--position` and `--size`; installed by the cask ([specs/007-shell-completions](specs/007-shell-completions/)) | F1 | 0.1.2 (released 2026-10-09) |
| Display as a positional argument: `dnm set [<display>] <label>` and `dnm remove\|undo\|show [<display>]`, with `--display` still accepted ([specs/008-positional-display](specs/008-positional-display/)); a change of syntax, so it takes 0.2.0 and moves every later feature back | F8 | 0.2.0 (released 2026-10-10) |
| Reuse of identical labeled images; `dnm cleanup` (replaces `prune`) for old and unseen labels, a last-seen record, and a nudge at 50 MB; nothing is deleted automatically ([specs/009-stamp-reuse-and-cleanup](specs/009-stamp-reuse-and-cleanup/), stage 1) | F4 | 0.2.1 (released 2026-11-03) |
| Several displays in one command: `set`, `remove` and `undo` act on every display named, checking all of them before the first change and stopping at the first failure ([specs/010-several-displays](specs/010-several-displays/)). Several Desktops of one display is potential feature F11 | F3 | 0.2.2 (released 2026-11-09) |
| `dnm cleanup --scan`: find labels of deleted Desktops exactly by visiting every Desktop (Accessibility, opt-in) ([specs/012-cleanup-scan](specs/012-cleanup-scan/), formerly stage 2 of spec 009); a bigger concept, so a minor version | F9 | 0.3.0 |
| Quiet flag: `-q` / `--quiet` (and `DNM_QUIET=1`) suppresses warnings, such as an alias overridden by a display's name, on every command; results and errors still print ([backlog](docs/backlog.md)) | F7 | 0.3.0 |
| `remove` repairs a Desktop that still shows a label macOS no longer reports (known issue KI-3) ([specs/013-remove-repair](specs/013-remove-repair/)); closed 2026-11-11: KI-3 did not reproduce | F6 | Closed, not built |
| **The menu-bar app and label editor** ([M2](#m2-the-menu-bar-app-and-label-editor), [specs/014-menu-bar-app](specs/014-menu-bar-app/)); `dnm` ships inside the app | **M2** | 0.4.0 |
| Nine label positions: a middle row (`left`, `center`, `right`) completes the grid, in `dnm` and the app ([specs/016-nine-positions](specs/016-nine-positions/)) | F12 | 0.6.0 |
| A Defaults pane in Settings with the same choices as Style and Preview; `dnm` follows those defaults for options left out, and a relabel keeps the label's options in both (decided 2026-12-12, reversing spec 014 FR-018; specs/017-shared-defaults, built, ships with 0.6.0) | F13 | 0.6.0 |
| Style and Preview in an ordinary window that can be moved anywhere, with a pop-up menu that chooses the display whose current Desktop it labels (decided 2026-12-12; specs/018-style-preview-window, built, ships with 0.6.0). The menu starts on the display where the window was opened and does not change when the window is moved, as in System Settings › Displays; with one display the name is shown alone, not as a menu. An entry shows the display's alias when it has one, else its name as macOS shows it (the spec checks how macOS names two identical displays). Choosing another display keeps the edits, previews them on that display's wallpaper and names the label they would replace. If the chosen display is disconnected, the window falls back to the display it is on and says so. Ways in and out (decided 2026-12-12, after the spec 017 live checks): an "Open Style and Preview…" button in Settings › Defaults opens it for the display Settings is on; a "Use as Defaults" button in the window saves its style, color, position and size as the label defaults (spec 017's store); and the app's Window menu has an entry that opens it whenever the app shows a menu bar (Settings, welcome window) | F14 | 0.6.0 |
| A more visible way into Style and Preview from the main window (specs/019-main-window-style-entry, built, ships with 0.6.0; decided by the agent while the maintainer was away, for review: a look line with the button beside it, typed text carried over, Window › Main Window; the Settings sidebar button was not built). Weighed in its spec (idea, 2026-12-12): a way back from Settings to the main window, either a Window menu entry beside Style and Preview or, less standard, a button at the foot of the Settings sidebar under About; the main window is a panel anchored to the menu-bar item, so the spec must say where it opens when that item is hidden | F15 | 0.6.0 |
| **Quick View: see every label, switch to one** ([M3](#m3-quick-view)) | **M3** | Not set |
| **Desktop groups, display roles and sites** ([M4](#m4-desktop-groups-display-roles-and-sites)) | **M4** | Not set |
| Apply a label file: `dnm apply <file>` runs `set` lines (display, label and later Desktop) in order, so a whole arrangement is one command; a base the app (M2) could build on ([backlog](docs/backlog.md)) | F10 | Late 0.x (just before or after M5) |
| **Official release: the cask listed, every release gate met** ([M5](#m5-packaging-and-release)) | **M5** | 1.0.0 |
| Multi-line labels: an app feature (M2), not a CLI one ([backlog](docs/backlog.md)) | F5 | After 1.0.0 at the earliest |
| **Live and dynamic wallpapers** ([M6](#m6-live-and-dynamic-wallpapers)) | **M6** | After 1.0.0 |

### Potential features

Ideas that keep their feature number but are not planned: they have no place in the order above and may never be
built.

| Description | Feature | Why not planned |
|---|---|---|
| Several Desktops of one display in one command, so the walk to find the display's Desktops happens once (the part of batch labeling that F3 left out; [backlog](docs/backlog.md)) | F11 | Demoted 2026-11-09: of little use, and hard to get right with several displays that each have several Desktops |

## Minimum viable product (M1)

**The command-line tool (M1's feature), signed, notarized and installable from an unlisted cask in the
`inquinity/homebrew-tap` tap (the first stage of the M5 feature).** Decided 2026-10-07.

Exit criteria:

1. One timing run (`Tests/live/live-timing.sh`) and one `Tests/live/live-desktops.sh` run pass on this
   Mac with the measured `--desktop` settings.
2. Spec 005 clarified for the MVP stage, then planned and built: a release procedure that signs with the
   Developer ID, notarizes, publishes the download on GitHub Releases, and updates the unlisted cask.
3. `brew install` of the quiet cask works on macOS 27 (Apple silicon; 0.4.0 was the last release for macOS 26, and Intel is out), and Gatekeeper
   accepts the tool.
4. A period of daily use; problems go to `specs/001-labels-and-cli/known-issues.md` or the backlog.

The menu-bar app (M2) comes after the MVP.

## Gates: M1 (MVP) versus M5 (1.0.0)

| Gate | M1: MVP (unlisted cask) | M5: 1.0.0 (listed) |
|---|---|---|
| Unit, contract and outskirts checks pass | yes | yes |
| Live checks on macOS 27 (26 only up to 0.4.0) | the ones above | the full quickstart (T070) |
| Signed and notarized build | yes | yes |
| Independent code review (`/code-review ultra`) | **open question** | yes (T091, T072) |
| Security review and CodeQL | **open question** | yes (T072) |
| CI workflow | no | yes (T006) |

The constitution requires its code and security reviews before any build is "signed and published". An
unlisted cask is still a published, signed download, so the MVP needs either those reviews or a written
constitution amendment for a preview stage; see the open decision in the maintainer's notes.

## Related

- [docs/backlog.md](docs/backlog.md): ideas not yet placed, such as display aliases, batch labeling, multi-line labels,
  cleaning up all labeled images, and a separate full-featured build.
- [specs/001-labels-and-cli/known-issues.md](specs/001-labels-and-cli/known-issues.md): KI-1 (the left-most
  Desktop's wallpaper is copied to new Desktops), KI-2 (Desktops of a display arrangement that is not
  connected are invisible) and KI-3 (a new Desktop that inherited a label could report "No label"; not reproduced in 2026-11).
- [docs/research/](docs/research/): how macOS ties Desktops to wallpapers, and Desktop-switching timings.
- [docs/app-and-cli.md](docs/app-and-cli.md): what only the app or only `dnm` offers, and why.
