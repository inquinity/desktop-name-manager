# Build and test tasks. SwiftPM's own folder (.build) is not used for our builds: everything goes to
# build.noindex, which Spotlight and Time Machine skip. Requires `just` (brew install just).

set shell := ["bash", "-eu", "-o", "pipefail", "-c"]

scratch := "build.noindex"

# List the available tasks.
default:
    @just --list

# Debug build of the library, dnm and the app's executables. Every build is counted on the build-number odometer and stamped with
# that and its commit (see scripts/build-stamp.sh), so `dnm --version` shows exactly what you run.
build *args:
    stamp="$(scripts/build-stamp.sh --bump)"; flags=(); while IFS= read -r flag; do flags+=("$flag"); done <<<"$stamp"; \
    swift build --scratch-path {{ scratch }} --force-resolved-versions "${flags[@]}" {{ args }}

# Optimized build of dnm (build.noindex/release/dnm), counted like `just build`.
build-release *args:
    stamp="$(scripts/build-stamp.sh --bump)"; flags=(); while IFS= read -r flag; do flags+=("$flag"); done <<<"$stamp"; \
    swift build -c release --scratch-path {{ scratch }} --force-resolved-versions "${flags[@]}" {{ args }}

# Development app bundle (build.noindex/app/Desktop Name Manager.app): a debug build, the .dev bundle ID and store,
# signed ad hoc. Installs nothing and registers no login item.
app: build
    scripts/make-app.sh --dev debug

# Open the development app. With DNM_STORE_DIR set, the app uses that store (as dnm does), for live checks.
run-app:
    #!/usr/bin/env bash
    set -euo pipefail
    bundle="build.noindex/app/Desktop Name Manager.app"
    [[ -d "$bundle" ]] || { echo "No app yet: run just app first" >&2; exit 1; }
    if [[ -n "${DNM_STORE_DIR:-}" ]]; then
        open --env DNM_STORE_DIR="$DNM_STORE_DIR" "$bundle"
    else
        open "$bundle"
    fi

# Unit and contract tests (they never change your real wallpaper). They do not count a build. The script tests
# run in throwaway repositories afterwards.
test *args:
    stamp="$(scripts/build-stamp.sh)"; flags=(); while IFS= read -r flag; do flags+=("$flag"); done <<<"$stamp"; \
    swift test --scratch-path {{ scratch }} --force-resolved-versions "${flags[@]}" {{ args }}; \
    Tests/scripts/build-stamp-test.sh; \
    Tests/scripts/make-app-test.sh

# Unused-code scan with outskirts (needs `brew install tiny-earth-moon/tap/outskirts`); see docs/RELEASING.md.
dead-code:
    scripts/outskirts.sh

# shellcheck every script, and check the shared files are current.
lint:
    shellcheck scripts/*.sh Tests/scripts/*.sh scripts/ver scripts/build-num scripts/build-id scripts/conventions-check scripts/local-secret
    scripts/conventions-check

# Preview the release notes `just release` would compose.
notes:
    scripts/compose-release-notes.sh --version "$(scripts/ver)" --name "Desktop Name Manager"

# Assemble the live-test kit to copy to another Mac (dist/dnm-live-kit).
kit:
    scripts/make-live-kit.sh

# RESEARCH ONLY: watch how macOS ties Desktops to wallpapers (private, read-only calls; never shipped).
observe *args:
    mkdir -p {{ scratch }}/research
    swiftc -O -o {{ scratch }}/research/space-observer prototype/space-observer.swift
    {{ scratch }}/research/space-observer {{ args }}

# Print "<version> build <build number>" from Version.xcconfig.
version:
    @printf '%s build %s\n' "$(scripts/ver)" "$(scripts/build-num)"

# Raise the target version above the latest release (minor|major). Never lowers it; repeating it changes nothing.
# `just publish record` already starts the next revision after a release.
bump segment:
    scripts/bump-version.sh {{ segment }}

# Takes the odometer's next build number, composes the notes, commits "Release <v> build <n>", makes the signed tag,
# then checks the gates. With --dev (docs/RELEASING.md, "Dev track"): only the signed tag dev-<v>-<n> on HEAD, no commit.
# Cut a release of the version in Version.xcconfig, or with --dev tag a dev build; pushes nothing.
release *args: _require-clean _require-notes
    #!/usr/bin/env bash
    set -euo pipefail
    dev=false
    for arg in {{ args }}; do
        case "$arg" in
            --dev) dev=true ;;
            *) echo "unknown argument: $arg (the only one is --dev)" >&2; exit 2 ;;
        esac
    done
    v="$(scripts/ver)"
    latest="$(git tag -l 'v[0-9]*.[0-9]*.[0-9]*' | sed 's/^v//' | sort -V | tail -n 1)"
    if [[ -n "$latest" ]]; then
        top="$(printf '%s\n%s\n' "$latest" "$v" | sort -V | tail -n 1)"
        if [[ "$latest" == "$v" || "$top" != "$v" ]]; then
            echo "target $v is not above the latest release v$latest: raise it with just bump <minor|major>" >&2; exit 1
        fi
    fi
    if [[ "$dev" == true ]]; then
        # A dev build changes nothing in the tree: the tag alone records its version and build number.
        existing="$(git tag --points-at HEAD --list "dev-$v-*")"
        if [[ -n "$existing" ]]; then
            echo "HEAD already carries the dev tag $existing: publish that, or commit something new" >&2; exit 1
        fi
        n="$(scripts/build-id --bump --number)"
        git tag -s "dev-$v-$n" -m "Desktop Name Manager $v build $n (dev build)"
        printf '\nTagged dev-%s-%s (signed). Checking the gates; then: just publish build --dev, notarize --dev, verify --dev; push, draft, publish with --dev --go; cask --dev --go --tap DIR [--uninstall-first]; reinstall --dev --go\n\n' "$v" "$n"
        scripts/release.sh "$v" check --dev
        exit 0
    fi
    n="$(scripts/bump-version.sh build)"
    notes="docs/release-notes/$v.md"
    scripts/compose-release-notes.sh --version "$v" --name "Desktop Name Manager" > "$notes.tmp"
    mv "$notes.tmp" "$notes"
    scripts/compose-release-notes.sh --stub > docs/release-notes/UNRELEASED.md.tmp
    mv docs/release-notes/UNRELEASED.md.tmp docs/release-notes/UNRELEASED.md
    git add Version.xcconfig "$notes" docs/release-notes/UNRELEASED.md
    git commit -m "Release $v build $n"
    git tag -s "v$v" -m "Desktop Name Manager $v"
    printf '\nTagged v%s (signed). Checking the gates; then: just publish build, notarize, verify, and push/draft/publish/cask with --go\n\n' "$v"
    scripts/release.sh "$v" check

# Run one stage of the release procedure (see scripts/release.sh --help); add --dev for a published dev build.
publish stage *args:
    scripts/release.sh "$(scripts/ver)" {{ stage }} {{ args }}

# (internal) fail before anything changes if the notes cannot be composed
_require-notes:
    @scripts/compose-release-notes.sh --check

# (internal) fail unless the working tree is clean
_require-clean:
    @[[ -z "$(git status --porcelain)" ]] || { echo "working tree is dirty -- commit or stash first" >&2; exit 1; }

# Remove build output.
clean:
    swift package clean --scratch-path {{ scratch }}
