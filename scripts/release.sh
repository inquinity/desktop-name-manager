#!/usr/bin/env bash
#
# The release procedure for the dnm command-line tool (spec 005, contracts/release-procedure.md).
# Runs on the maintainer's Mac, one stage at a time:
#
#   check -> build -> notarize -> verify -> push -> draft -> publish -> cask -> reinstall -> record
#
# `just release` prepares a release of the version in Version.xcconfig first (the odometer's next build number, notes,
# "Release X build N" commit, signed tag), `just publish <stage>` runs these stages for it, and `record`
# finally moves Version.xcconfig to the next revision.
#
# --dev runs the same stages for a published dev build (docs/RELEASING.md, "Dev track"): named by the signed tag
# dev-<version>-<n> that `just release --dev` put on HEAD, built, signed and notarized like a release but stamped as a
# dev build (it shows its commit), published as a GitHub pre-release that is never Latest, pushed as the tag alone,
# and written only into the desktop-name-manager@dev cask. A release's cask stage writes @dev too, so dev-track Macs
# move on to the release. A dev build has no gate record, and record is not used for it.
#
# Nothing is published, pushed or changed in the tap unless that stage is run with --go. Credentials
# (SIGNING_IDENTITY, NOTARY_PROFILE) come from scripts/local-secret: the environment, else the local, git-ignored
# Secrets.xcconfig; the identity can also be found in the keychain. No default, and never printed.
#
# Usage: scripts/release.sh <version> <stage> [--dev] [--dry-run] [--go] [--tap DIR] [--uninstall-first] [--help]

set -euo pipefail

# Define color codes for terminal output
COLOR_GREEN="\e[32m"         # Used for success messages and instructions
COLOR_RED="\e[31m"           # Used for error messages and warnings
COLOR_YELLOW="\e[33m"        # Used for help text, lists, and informational content
COLOR_MAGENTA="\e[35m"       # Available for general use
COLOR_CYAN="\e[36m"          # Available for general use
COLOR_BLUE="\e[34m"          # Available for general use; does not show on screen well
COLOR_BRIGHTYELLOW="\e[93m"  # Used for highlighting important actions and status
COLOR_RESET="\e[0m"          # Used to reset color formatting

# Function to print colored output
print_colored() {
    local color=$1
    local message=$2
    printf "%b%s%b\n" "$color" "$message" "$COLOR_RESET"
}

repository_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
release_repository="inquinity/desktop-name-manager"
temporary_tap="dnmrelease/check"
cask_token="desktop-name-manager"
dev_cask_token="desktop-name-manager@dev"
published_tap="inquinity/tap"
stages="check build notarize verify push draft publish cask reinstall record"

version=""
stage=""
dev=false
dry_run=false
go=false
uninstall_first=false
tap_directory=""
temporary_directory=""
unmet_gates=0

usage() {
    print_colored "$COLOR_YELLOW" "Usage: scripts/release.sh <version> <stage> [--dev] [--dry-run] [--go] [--tap DIR] [--uninstall-first] [--help]"
    print_colored "$COLOR_YELLOW" "Stages, in order: ${stages}"
    print_colored "$COLOR_YELLOW" "  check     the gates (clean tree, signed tag on HEAD, version, tests, outskirts, live checks, reviews)"
    print_colored "$COLOR_YELLOW" "  build     release build, binary checks, signing, zip and SHA-256"
    print_colored "$COLOR_YELLOW" "  notarize  submit the zip to Apple and wait (up to 30 minutes)"
    print_colored "$COLOR_YELLOW" "  verify    run a quarantined copy as a user's Mac would; compare the checksum"
    print_colored "$COLOR_YELLOW" "  push      push main and the tag to origin (needs --go)"
    print_colored "$COLOR_YELLOW" "  draft     create a draft GitHub release (needs --go)"
    print_colored "$COLOR_YELLOW" "  publish   make the draft public (needs --go)"
    print_colored "$COLOR_YELLOW" "  cask      audit and test the casks in a temporary local tap, write them into --tap DIR (needs --go); never pushes"
    print_colored "$COLOR_YELLOW" "            a release writes ${cask_token} and ${dev_cask_token}; a dev build only ${dev_cask_token}"
    print_colored "$COLOR_YELLOW" "  reinstall put back the cask the cask stage removed, once the tap serves it (needs --go)"
    print_colored "$COLOR_YELLOW" "  record    append the procedure log to the gate record and start the next revision (not for --dev)"
    print_colored "$COLOR_YELLOW" "  --dev     a published dev build, named by the signed tag dev-<version>-<n> on HEAD (just release --dev):"
    print_colored "$COLOR_YELLOW" "            a pre-release, never Latest; push sends the tag alone; cask writes only ${dev_cask_token}"
    print_colored "$COLOR_YELLOW" "  --uninstall-first  with cask: uninstall the cask installed on this Mac for the test (reinstall restores it)"
    print_colored "$COLOR_YELLOW" "  --dry-run  with check or build: list every unmet gate, sign ad hoc if no identity is set, send nothing"
    print_colored "$COLOR_YELLOW" "Credentials: SIGNING_IDENTITY and NOTARY_PROFILE, from the environment or the git-ignored Secrets.xcconfig"
    print_colored "$COLOR_YELLOW" "(see Secrets.xcconfig.example); the keychain's only Developer ID identity is used if no identity is set. Never printed."
}

die() {
    print_colored "$COLOR_RED" "release: $1" >&2
    exit "${2:-1}"
}

cleanup() {
    if [[ -n "$temporary_directory" && -d "$temporary_directory" ]]; then
        rm -rf "$temporary_directory"
    fi
}

# --- Arguments -------------------------------------------------------------------------------------

while (($# > 0)); do
    case "$1" in
        --dev) dev=true; shift ;;
        --dry-run) dry_run=true; shift ;;
        --go) go=true; shift ;;
        --tap) tap_directory="${2:?--tap needs a folder}"; shift 2 ;;
        --uninstall-first) uninstall_first=true; shift ;;
        -h|--help) usage; exit 0 ;;
        -*) print_colored "$COLOR_RED" "Unknown option: $1"; usage; exit 2 ;;
        *)
            if [[ -z "$version" ]]; then version="$1"
            elif [[ -z "$stage" ]]; then stage="$1"
            else print_colored "$COLOR_RED" "Unexpected argument: $1"; usage; exit 2
            fi
            shift ;;
    esac
done

[[ -n "$version" && -n "$stage" ]] || { usage; exit 2; }
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "the version must look like 1.2.3, not \"${version}\"" 2
[[ " ${stages} " == *" ${stage} "* ]] || die "unknown stage \"${stage}\"; stages: ${stages}" 2

if "$dev"; then
    [[ "$stage" != "record" ]] || die "record is not used for a dev build: the target version does not move" 2
    # A published dev build is named by its signed tag dev-<version>-<n>; <n> is its build number. check, build and push
    # need it on HEAD (just release --dev put it there). The later stages may run after HEAD has moved on: they take
    # the tag on HEAD if there is one, else the highest-numbered dev-<version>-* tag, and say which.
    dev_tags="$(git -C "$repository_root" tag --points-at HEAD --list "dev-${version}-*")"
    if [[ -z "$dev_tags" && " check build push " != *" ${stage} "* ]]; then
        dev_tags="$(git -C "$repository_root" tag --list "dev-${version}-*" | sort -t- -k3,3n | tail -n 1)"
        [[ -z "$dev_tags" ]] || print_colored "$COLOR_YELLOW" "No dev tag on HEAD: using ${dev_tags}, the highest for ${version}."
    fi
    [[ -n "$dev_tags" && "$dev_tags" != *$'\n'* ]] \
        || die "a --dev ${stage} needs exactly one tag dev-${version}-<n> on HEAD: run just release --dev first"
    [[ "$dev_tags" =~ ^dev-[0-9]+\.[0-9]+\.[0-9]+-([0-9]+)$ ]] || die "${dev_tags} is not a dev-<version>-<n> tag"
    build_number="${BASH_REMATCH[1]}"
    tag="$dev_tags"
    # What the dev build prints for --version: like any dev build, with its commit (scripts/build-stamp.sh --dev-build,
    # from a clean tree, so never with "+"). Taken from the tag, so a later edit or a moved HEAD does not change it.
    release_display="${version} build ${build_number} · $(git -C "$repository_root" rev-parse --short=7 "${tag}^{commit}")"
    release_subject=""
    release_title="Desktop Name Manager ${version} build ${build_number} (dev build)"
    # The cask this build is published in.
    published_cask="$dev_cask_token"
    artifact_directory="${repository_root}/build.noindex/release-artifacts/${tag}"
    zip_name="desktop-name-manager-${version}-${build_number}-arm64.zip"
else
    tag="v${version}"
    # The release commit holds the release's build number; read it from HEAD, which is what gets built and tagged.
    build_number="$(git -C "$repository_root" show HEAD:Version.xcconfig \
        | awk -F' *= *' '$1 == "CURRENT_PROJECT_VERSION" { print $2; exit }')"
    [[ "$build_number" =~ ^[0-9]+$ ]] || die "no build number in Version.xcconfig at HEAD"
    # What a release build of this version prints for --version.
    release_display="${version} build ${build_number}"
    release_subject="Release ${version} build ${build_number}"
    release_title="Desktop Name Manager ${version}"
    published_cask="$cask_token"
    artifact_directory="${repository_root}/build.noindex/release-artifacts/${version}"
    zip_name="desktop-name-manager-${version}-arm64.zip"
fi
notes_file="${repository_root}/docs/release-notes/${version}.md"
app_name="Desktop Name Manager.app"
payload="${artifact_directory}/payload"
zip_path="${artifact_directory}/${zip_name}"
gate_record="${repository_root}/specs/005-packaging-and-release/releases/${version}.md"
procedure_log="${artifact_directory}/procedure-log.md"
dry_run_note=""
if "$dry_run"; then
    # Dry-run results never reach the gate record.
    procedure_log="${artifact_directory}/dry-run-log.md"
    dry_run_note=" (dry run)"
fi

cd "$repository_root"
mkdir -p "$artifact_directory"
temporary_directory="$(mktemp -d "${TMPDIR:-/tmp}/dnm-release.XXXXXX")"
trap cleanup EXIT

# A dev build has no gate record: its procedure log stays in its artifact folder.
"$dev" || [[ -f "$gate_record" ]] || die "no gate record for ${version}: create ${gate_record#"${repository_root}"/} first"

# --- Helpers ---------------------------------------------------------------------------------------

# Results go to a log in the build folder: writing the tracked gate record would dirty the tree, and the
# release build refuses a dirty tree. The record stage copies the log into the gate record at the end.
log_result() {
    local line
    line="- $(date -u +%Y-%m-%dT%H:%M:%SZ) ${stage}${dry_run_note}: $1"
    printf "%s\n" "$line" >>"$procedure_log"
    print_colored "$COLOR_GREEN" "$1"
}

require_command() {
    command -v "$1" >/dev/null || die "the command \"$1\" is needed for ${stage}"
}

require_go() {
    # require_go <what would happen>
    if ! "$go"; then
        print_colored "$COLOR_YELLOW" "${stage} would: $1"
        die "${stage} changes something outside this Mac; run it again with --go"
    fi
}

require_file() {
    [[ -f "$1" ]] || die "${1#"${repository_root}"/} is missing: run the $2 stage first"
}

recorded_sha256() {
    require_file "${zip_path}.sha256" build
    awk '{print $1}' "${zip_path}.sha256"
}

# gate <description> <command...>: a gate that must pass. Under --dry-run, unmet gates are counted and
# listed instead of stopping at the first.
gate() {
    local description=$1
    shift
    if "$@"; then
        print_colored "$COLOR_GREEN" "PASS  ${description}"
    elif "$dry_run"; then
        print_colored "$COLOR_RED" "UNMET ${description}"
        unmet_gates=$((unmet_gates + 1))
    else
        die "gate not met: ${description}"
    fi
}

tree_is_clean() { [[ -z "$(git status --porcelain)" ]]; }

tag_is_signed_on_head() {
    git rev-parse -q --verify "refs/tags/${tag}" >/dev/null || return 1
    [[ "$(git cat-file -t "$tag")" == "tag" ]] || return 1
    [[ "$(git rev-list -n 1 "$tag")" == "$(git rev-parse HEAD)" ]] || return 1
    git tag -v "$tag" >/dev/null 2>&1
}

source_version() { scripts/ver; }

version_matches_source() { [[ "$(source_version)" == "$version" ]]; }

head_is_release_commit() { [[ "$(git log -1 --format=%s)" == "$release_subject" ]]; }

release_notes_exist() { [[ -s "$notes_file" ]]; }

unreleased_notes_compose() { scripts/compose-release-notes.sh --check >/dev/null 2>&1; }

version_is_unreleased() { ! gh release view "$tag" --repo "$release_repository" >/dev/null 2>&1; }

tests_pass() { just test >"${temporary_directory}/test.log" 2>&1; }

lint_passes() { just lint >"${temporary_directory}/lint.log" 2>&1; }

dead_code_is_clean() { just dead-code >"${temporary_directory}/outskirts.log" 2>&1; }

acknowledgements_current() { scripts/make-acknowledgements.sh --check >/dev/null 2>&1; }

live_checks_recorded() {
    local notes="specs/001-labels-and-cli/review-notes.md"
    grep -qE '^### Live run.*macOS 27' "$notes"
}

maintainer_gates_checked() {
    # Every checkbox under "## Maintainer gates" in the gate record is ticked.
    # Read the section first: grep -q at the end of a pipe can make the pipe fail under pipefail (SC2337).
    local section
    section="$(awk '/^## Maintainer gates/{inside=1; next} /^## /{inside=0} inside' "$gate_record")" || return 1
    ! grep -q '^- \[ \]' <<<"$section"
}

# The signing identity and the notary profile come from scripts/local-secret: the environment (SIGNING_IDENTITY,
# NOTARY_PROFILE), else the git-ignored Secrets.xcconfig, and for the identity alone the keychain's only
# "Developer ID Application" identity. There is no default, and neither value is ever printed.
resolve_signing_identity() {
    [[ -n "${SIGNING_IDENTITY:-}" ]] && return 0
    SIGNING_IDENTITY="$("${repository_root}/scripts/local-secret" --signing-identity 2>/dev/null)" || SIGNING_IDENTITY=""
    return 0
}

resolve_notary_profile() {
    [[ -n "${NOTARY_PROFILE:-}" ]] && return 0
    NOTARY_PROFILE="$("${repository_root}/scripts/local-secret" NOTARY_PROFILE 2>/dev/null)" || NOTARY_PROFILE=""
    return 0
}

signing_identity_usable() {
    resolve_signing_identity
    [[ -n "${SIGNING_IDENTITY:-}" ]] || return 1
    local identities
    identities="$(security find-identity -v -p codesigning 2>/dev/null)" || return 1
    grep -qF -- "$SIGNING_IDENTITY" <<<"$identities"
}

notary_profile_usable() {
    resolve_notary_profile
    [[ -n "${NOTARY_PROFILE:-}" ]] || return 1
    xcrun notarytool history --keychain-profile "$NOTARY_PROFILE" >/dev/null 2>&1
}

# --- Stages ----------------------------------------------------------------------------------------

stage_check() {
    require_command gh
    require_command just
    gate "the working tree is clean" tree_is_clean
    gate "${tag} is a signed, annotated tag on HEAD" tag_is_signed_on_head
    gate "${version} is the version in Version.xcconfig (found $(source_version))" version_matches_source
    if "$dev"; then
        # A dev build may come from any commit, and its notes are composed from UNRELEASED.md, which stays.
        print_colored "$COLOR_YELLOW" "NOTE  dev build from $(git rev-parse --abbrev-ref HEAD) at $(git rev-parse --short HEAD)"
        gate "docs/release-notes/UNRELEASED.md composes" unreleased_notes_compose
    else
        gate "HEAD is the release commit \"${release_subject}\"" head_is_release_commit
        gate "docs/release-notes/${version}.md exists" release_notes_exist
    fi
    if "$dry_run"; then
        print_colored "$COLOR_YELLOW" "SKIP  no GitHub release ${tag} yet (dry run: not asked)"
    else
        gate "no GitHub release ${tag} exists yet" version_is_unreleased
    fi
    gate "live checks are recorded for macOS 27" live_checks_recorded
    gate "Acknowledgements.md is up to date (license check)" acknowledgements_current
    if ! "$dev"; then
        gate "every maintainer gate in ${gate_record#"${repository_root}"/} is checked" maintainer_gates_checked
    fi
    gate "just test passes" tests_pass
    gate "just lint passes (shellcheck, and the shared files are current)" lint_passes
    gate "just dead-code finds no unused code" dead_code_is_clean
    if "$dry_run" && ((unmet_gates > 0)); then
        print_colored "$COLOR_RED" "${unmet_gates} gate(s) unmet."
        exit 1
    fi
    log_result "all gates met for ${version} at $(git rev-parse --short HEAD)"
}

stage_build() {
    require_command codesign
    require_command ditto
    local signing_identity="-"
    if "$dry_run"; then
        # A real signature asks Apple's timestamp server; a dry run sends nothing anywhere.
        print_colored "$COLOR_YELLOW" "Dry run: signing ad hoc."
    elif signing_identity_usable; then
        signing_identity="$SIGNING_IDENTITY"
    else
        die "no usable signing identity: set SIGNING_IDENTITY in the environment or in Secrets.xcconfig (needed when the keychain has no single Developer ID Application identity)"
    fi

    # A release stamp needs a clean tree and the signed tag on HEAD (check said so, but a commit since then would
    # otherwise be signed and notarized, and only push would notice); a dry run on a dirty tree builds an interim
    # stamp instead.
    if ! "$dry_run"; then
        tree_is_clean || die "the working tree is not clean: a release build comes from the tagged commit alone, so commit or discard the changes and retry"
        tag_is_signed_on_head || die "${tag} is not a signed tag on HEAD: run the check stage again"
    fi
    local stamp_options=(--release) expected_version="$release_display"
    "$dev" && stamp_options=(--dev-build "$build_number")
    if "$dry_run" && ! tree_is_clean; then
        stamp_options=()
        expected_version=""
        print_colored "$COLOR_YELLOW" "Dirty tree: building with an interim stamp for the dry run."
    fi
    # Captured first, so a refused stamp stops the stage with its own message. (The empty-array form keeps bash 3.2
    # from treating an empty array as unset under set -u.)
    local stamp_output stamp_flags=() stamp_flag
    stamp_output="$(scripts/build-stamp.sh ${stamp_options[@]+"${stamp_options[@]}"})" || die "the build stamp was refused (see above)"
    while IFS= read -r stamp_flag; do
        stamp_flags+=("$stamp_flag")
    done <<<"$stamp_output"

    print_colored "$COLOR_BRIGHTYELLOW" "Building dnm and the app ${version} for arm64..."
    local build_arguments=(-c release --arch arm64 --scratch-path build.noindex --force-resolved-versions)
    swift build "${build_arguments[@]}" --product dnm "${stamp_flags[@]}"
    swift build "${build_arguments[@]}" --product DesktopNameManager "${stamp_flags[@]}"
    local bin_path
    bin_path="$(swift build "${build_arguments[@]}" --show-bin-path)"
    [[ -x "${bin_path}/dnm" && -x "${bin_path}/DesktopNameManager" ]] || die "the build produced no dnm or app binary in ${bin_path}"

    rm -rf "$payload"
    mkdir -p "$payload"
    # The bundle is assembled from this build (contracts/app-bundle.md); signing is done below.
    scripts/make-app.sh --build-directory "$bin_path" --output "$payload" release
    cp LICENSE Acknowledgements.md "$payload/"
    # The license files of the components compiled in (constitution 2.1.0).
    local license_file
    while IFS= read -r license_file; do
        mkdir -p "${payload}/$(dirname "$license_file")"
        cp "$license_file" "${payload}/${license_file}"
    done < <(scripts/make-acknowledgements.sh --binary-license-files)
    local app="${payload}/${app_name}"
    local binary="${app}/Contents/Helpers/dnm"
    local app_binary="${app}/Contents/MacOS/DesktopNameManager"

    local reported_version
    reported_version="$("$binary" --version)"
    if [[ -n "$expected_version" && "$reported_version" != "$expected_version" ]]; then
        die "the release build reports ${reported_version}, not ${expected_version}"
    fi
    [[ "$(plutil -extract CFBundleShortVersionString raw -o - "${app}/Contents/Info.plist")" == "$version" ]] \
        || die "the app's Info.plist does not carry version ${version}"
    if [[ -n "$expected_version" ]]; then
        [[ "$(plutil -extract CFBundleVersion raw -o - "${app}/Contents/Info.plist")" == "$build_number" ]] \
            || die "the app's Info.plist does not carry build ${build_number}"
        [[ "$(plutil -extract CFBundleIdentifier raw -o - "${app}/Contents/Info.plist")" == "com.altmansoftwaredesign.desktop-name-manager" ]] \
            || die "the app does not carry the release bundle identifier"
    fi
    log_result "built dnm ${reported_version} for $(lipo -archs "$binary") and the app"
    generate_completion_files "$binary" "$payload"

    # Security plan S7: no build folder, home folder or user name inside either executable.
    local leaked="" executable text needle
    for executable in "$binary" "$app_binary"; do
        text="$(strings -a "$executable")" || die "could not read the strings of $(basename "$executable")"
        for needle in "$repository_root" "$HOME" "$(id -un)"; do
            if grep -qF -- "$needle" <<<"$text"; then leaked="yes"; fi
        done
    done
    [[ -z "$leaked" ]] || die "an executable contains the build folder, the home folder or the user name"
    log_result "no build folder, home folder or user name in dnm or the app"

    # Only system libraries, and none for networking or private frameworks (the linkage test's rules).
    local libraries
    for executable in "$binary" "$app_binary"; do
        libraries="$(otool -L "$executable" | tail -n +2 | awk '{print $1}')"
        if [[ -n "$(grep -vE '^(/usr/lib/|/System/Library/Frameworks/)' <<<"$libraries" || true)" ]]; then
            die "$(basename "$executable") links a library outside /usr/lib and /System/Library/Frameworks"
        fi
        if grep -qE 'Network\.framework|CFNetwork|SkyLight|WebKit|SystemConfiguration|NetworkExtension|MultipeerConnectivity|libcurl|PrivateFrameworks' <<<"$libraries"; then
            die "$(basename "$executable") links a networking or private framework"
        fi
    done
    log_result "dnm and the app link only allowed system libraries"

    # Hardened runtime, no entitlements, nested code first and then the bundle (no --deep: it hides what is
    # signed). A secure timestamp needs a real identity (and the network).
    local timestamp_option="--timestamp"
    [[ "$signing_identity" == "-" ]] && timestamp_option="--timestamp=none"
    codesign --force --sign "$signing_identity" --options runtime "$timestamp_option" \
        --identifier com.altmansoftwaredesign.dnm "$binary"
    codesign --force --sign "$signing_identity" --options runtime "$timestamp_option" "$app"
    codesign --verify --deep --strict --verbose=2 "$app"
    if [[ -n "$(codesign -d --entitlements - "$app" 2>/dev/null)" || -n "$(codesign -d --entitlements - "$binary" 2>/dev/null)" ]]; then
        die "the app or dnm carries entitlements; a release has none"
    fi
    if [[ "$signing_identity" != "-" ]]; then
        local details signed
        for signed in "$binary" "$app"; do
            details="$(codesign -dvv "$signed" 2>&1)"
            grep -q "Authority=Developer ID Application" <<<"$details" || die "the signature of $(basename "$signed") is not a Developer ID Application signature"
            grep -qE "flags=.*runtime" <<<"$details" || die "the signature of $(basename "$signed") lacks the hardened runtime"
        done
        log_result "dnm, then the app, signed with a Developer ID Application identity, hardened runtime, timestamp, no entitlements"
    else
        log_result "signed ad hoc (dry run)"
    fi

    make_zip
    # A new build voids an earlier notarization and verification: they are tied to a zip by its SHA-256.
    rm -f "${artifact_directory}/notarization.json" "${artifact_directory}/notarized.sha256" "${artifact_directory}/verified.sha256"
    log_result "${zip_name}: SHA-256 $(recorded_sha256)"
}

# The download: the payload folder, as it is now (the notarize stage zips it again once the ticket is stapled).
# Extended attributes are left out (the signature is in the files; ditto would store them as "._" files).
make_zip() {
    rm -f "$zip_path" "${zip_path}.sha256"
    ditto -c -k --norsrc --noextattr --noqtn "$payload" "$zip_path"
    local listing contents expected
    listing="$(zipinfo -1 "$zip_path")" || die "could not list the zip"
    contents="$(grep -v '/$' <<<"$listing" | sort | tr '\n' ';')"
    expected="$(cd "$payload" && find . -type f | sed 's|^\./||' | sort | tr '\n' ';')"
    [[ "$contents" == "$expected" ]] || die "the zip does not hold exactly the payload folder's files"
    ! grep -qE '(^|/)(\._|\.DS_Store)' <<<"$listing" || die "the zip holds resource-fork or Finder files"
    (cd "$artifact_directory" && shasum -a 256 "$zip_name" >"${zip_name}.sha256")
}

stage_notarize() {
    require_file "$zip_path" build
    notary_profile_usable || die "no usable notary profile: set NOTARY_PROFILE in the environment or in Secrets.xcconfig, naming a notarytool keychain profile that can sign in"
    print_colored "$COLOR_BRIGHTYELLOW" "Submitting ${zip_name} to Apple's notary service (waiting up to 30 minutes)..."
    local result="${artifact_directory}/notarization.json"
    xcrun notarytool submit "$zip_path" --keychain-profile "$NOTARY_PROFILE" --wait --timeout 30m \
        --output-format json >"$result" || true
    local status submission
    status="$(plutil -extract status raw -o - "$result" 2>/dev/null || printf 'unknown')"
    submission="$(plutil -extract id raw -o - "$result" 2>/dev/null || printf 'unknown')"
    if [[ "$status" != "Accepted" ]]; then
        if [[ "$submission" != "unknown" ]]; then
            xcrun notarytool log "$submission" --keychain-profile "$NOTARY_PROFILE" || true
        fi
        die "notarization ended with status \"${status}\" (submission ${submission})"
    fi
    # Only the start of Apple's submission id is recorded: enough to find it in `notarytool history`, and the
    # gate record is public (the hygiene scan refuses UUID-shaped identifiers).
    log_result "notarized: status Accepted, submission ${submission:0:8}…"
    # Staple the ticket to the app, so it passes Gatekeeper offline, and zip it again: the download is the stapled
    # app, and the checksum is of that zip.
    [[ -d "${payload}/${app_name}" ]] || die "no payload folder: run the build stage again"
    # The ticket can take a little while to reach Apple's ticket service after "Accepted".
    local staple_attempt stapled=false
    for staple_attempt in 1 2 3 4 5 6; do
        if xcrun stapler staple "${payload}/${app_name}"; then stapled=true; break; fi
        print_colored "$COLOR_YELLOW" "Stapling failed (try ${staple_attempt} of 6); the ticket may not be available yet..."
        sleep 20
    done
    "$stapled" || die "the ticket could not be stapled to the app: run the notarize stage again later"
    xcrun stapler validate "${payload}/${app_name}"
    codesign --verify --deep --strict "${payload}/${app_name}" || die "stapling broke the app's signature"
    make_zip
    recorded_sha256 >"${artifact_directory}/notarized.sha256"
    log_result "stapled the ticket to the app and zipped it again: SHA-256 $(recorded_sha256)"
}

stage_verify() {
    require_file "$zip_path" build
    require_file "${artifact_directory}/notarization.json" notarize
    [[ "$(cat "${artifact_directory}/notarized.sha256" 2>/dev/null)" == "$(recorded_sha256)" ]] \
        || die "this zip is not the notarized and stapled one: run build and notarize again"
    (cd "$artifact_directory" && shasum -a 256 -c "${zip_name}.sha256" >/dev/null) || die "the zip no longer matches its SHA-256"
    local unpacked="${temporary_directory}/unpacked"
    ditto -x -k "$zip_path" "$unpacked"
    local app="${unpacked}/${app_name}"
    local binary="${app}/Contents/Helpers/dnm"
    # Mark it as downloaded, as a browser or Homebrew would, so macOS performs its first-run check.
    # The license files are read-only in the bundle, and xattr cannot mark a read-only file: this copy is temporary.
    chmod -R u+w "$unpacked"
    xattr -rw com.apple.quarantine "0081;$(printf '%x' "$(date +%s)");dnm-release;" "$app"
    local reported
    reported="$("$binary" --version)" || die "macOS refused to run the quarantined dnm"
    [[ "$reported" == "$release_display" ]] || die "the downloaded dnm reports ${reported}, not ${release_display}"
    log_result "a quarantined copy of dnm ran and reported ${reported} (macOS's first-run check passed)"
    codesign --verify --deep --strict "$app" || die "the downloaded app's signature does not verify"
    xcrun stapler validate "$app" >/dev/null || die "the downloaded app has no valid notarization ticket"
    spctl --assess --type execute --verbose=2 "$app" 2>"${temporary_directory}/spctl.log" \
        || die "Gatekeeper rejects the downloaded app: $(tr '\n' ';' <"${temporary_directory}/spctl.log")"
    grep -q "Notarized Developer ID" "${temporary_directory}/spctl.log" || die "Gatekeeper accepts the app but not as Notarized Developer ID"
    log_result "the quarantined app: signature verifies, ticket stapled, Gatekeeper accepts it (Notarized Developer ID)"
    if command -v syspolicy_check >/dev/null; then
        local policy_log="${temporary_directory}/syspolicy.log"
        if syspolicy_check distribution "$app" >"$policy_log" 2>&1; then
            log_result "syspolicy_check distribution on the app: no issues"
        else
            # The ticket is stapled, so nothing should be left to report.
            die "syspolicy_check distribution found: $(tr '\n' ';' <"$policy_log" | cut -c1-300)"
        fi
    fi
    recorded_sha256 >"${artifact_directory}/verified.sha256"
    log_result "checksum matches: $(recorded_sha256)"
}

render_release_notes() {
    local notes="${artifact_directory}/release-notes.md" sha template="packaging/release-notes.md.template"
    sha="$(recorded_sha256)"
    local body toolchain commit composed
    if "$dev"; then
        # A dev build's notes are composed from UNRELEASED.md, which stays where it is.
        template="packaging/dev-build-notes.md.template"
        composed="${temporary_directory}/composed-notes.md"
        scripts/compose-release-notes.sh --version "$version" --name "Desktop Name Manager" >"$composed" \
            || die "the notes in docs/release-notes/UNRELEASED.md do not compose"
    else
        [[ -s "$notes_file" ]] || die "docs/release-notes/${version}.md is missing: run just release first"
        composed="$notes_file"
    fi
    # The composed notes without their title (GitHub shows the release title).
    body="$(sed '1{/^# /d;}' "$composed" | sed '/./,$!d')"
    toolchain="$(swift --version 2>&1 | head -n 1)"
    commit="$(git rev-parse --short "${tag}^{commit}")"
    NOTES="$body" TOOLCHAIN="$toolchain" COMMIT="$commit" SHA="$sha" VERSION="$version" BUILD="$build_number" \
        TAG="$tag" ZIP="$zip_name" \
        perl -0pe 's/\@NOTES\@/$ENV{NOTES}/g; s/\@TOOLCHAIN\@/$ENV{TOOLCHAIN}/g; s/\@COMMIT\@/$ENV{COMMIT}/g;
                   s/\@SHA256\@/$ENV{SHA}/g; s/\@BUILD\@/$ENV{BUILD}/g; s/\@VERSION\@/$ENV{VERSION}/g;
                   s/\@TAG\@/$ENV{TAG}/g; s/\@ZIP\@/$ENV{ZIP}/g' \
        "$template" >"$notes"
    printf "%s" "$notes"
}

stage_push() {
    if "$dev"; then
        require_go "push the tag ${tag} to origin (not main)"
        tag_is_signed_on_head || die "${tag} is not a signed tag on HEAD: run just release --dev first"
        # A dev build may come from any branch; pushing its tag publishes that commit, and nothing else.
        git push origin "refs/tags/${tag}"
        log_result "pushed ${tag} to origin (the tag alone)"
        return 0
    fi
    require_go "push main and the tag ${tag} to origin"
    tag_is_signed_on_head || die "${tag} is not a signed tag on HEAD: run just release first"
    [[ "$(git rev-parse --abbrev-ref HEAD)" == "main" ]] || die "not on main"
    git push origin main
    git push origin "$tag"
    log_result "pushed main and ${tag} to origin"
}

stage_draft() {
    local kind_note=""
    "$dev" && kind_note=", marked as a pre-release that is never Latest"
    require_go "create a DRAFT release ${tag} on ${release_repository} with ${zip_name} and its .sha256 (not public)${kind_note}"
    require_command gh
    require_file "$zip_path" build
    grep -q "Accepted" "${artifact_directory}/notarization.json" 2>/dev/null || die "the zip is not notarized: run notarize and verify first"
    [[ "$(cat "${artifact_directory}/notarized.sha256" 2>/dev/null)" == "$(recorded_sha256)" ]] \
        || die "this zip is not the one that was notarized and stapled: run build, notarize and verify again"
    [[ "$(cat "${artifact_directory}/verified.sha256" 2>/dev/null)" == "$(recorded_sha256)" ]] \
        || die "this zip was not verified: run verify first"
    local notes
    notes="$(render_release_notes)"
    local kind_options=()
    "$dev" && kind_options=(--prerelease --latest=false)
    gh release create "$tag" "$zip_path" "${zip_path}.sha256" --repo "$release_repository" --draft --verify-tag \
        ${kind_options[@]+"${kind_options[@]}"} --title "$release_title" --notes-file "$notes"
    log_result "draft release ${tag} created${kind_note}"
}

stage_publish() {
    local kind_note="" kind_options=()
    if "$dev"; then
        kind_note=" as a pre-release, never Latest"
        kind_options=(--prerelease --latest=false)
    fi
    require_go "check the draft ${tag}'s download against the recorded SHA-256, then make the release PUBLIC${kind_note}"
    require_command gh
    local is_draft
    is_draft="$(gh release view "$tag" --repo "$release_repository" --json isDraft -q .isDraft 2>/dev/null)" \
        || die "there is no release ${tag}: run draft first"
    [[ "$is_draft" == "true" ]] || die "${tag} is already published"
    local downloaded="${temporary_directory}/downloaded"
    gh release download "$tag" --repo "$release_repository" --pattern "$zip_name" --dir "$downloaded"
    [[ "$(shasum -a 256 "${downloaded}/${zip_name}" | awk '{print $1}')" == "$(recorded_sha256)" ]] \
        || die "the draft's ${zip_name} does not match the recorded SHA-256"
    gh release edit "$tag" --repo "$release_repository" --draft=false --verify-tag ${kind_options[@]+"${kind_options[@]}"}
    if "$dev"; then
        [[ "$(gh release view "$tag" --repo "$release_repository" --json isPrerelease -q .isPrerelease)" == "true" ]] \
            || die "${tag} was published but is not a pre-release: mark it as one on GitHub now"
    fi
    log_result "release ${tag} published${kind_note}"
}

# Shell completions (spec 007), generated by the binary being released so they always match it: a zsh file per
# command name and one bash file that registers both. The zip check and the cask test depend on these names.
generate_completion_files() {
    local binary="$1" directory="$2/completions" completion_file
    mkdir -p "$directory"
    "$binary" --generate-completion-script zsh >"${directory}/_dnm"
    # desktop-name is the same program under a second name: reuse dnm's completion function.
    printf '#compdef desktop-name\n_dnm "$@"\n' >"${directory}/_desktop-name"
    { "$binary" --generate-completion-script bash; printf 'complete -o filenames -F _dnm desktop-name\n'; } >"${directory}/dnm.bash"
    for completion_file in _dnm _desktop-name dnm.bash; do
        [[ -s "${directory}/${completion_file}" ]] || die "the completion file ${completion_file} is empty"
    done
    grep -q '^#compdef dnm$' "${directory}/_dnm" || die "completions/_dnm does not start with #compdef dnm"
    { grep -q 'complete -o filenames -F _dnm dnm$' "${directory}/dnm.bash" \
        && grep -q 'complete -o filenames -F _dnm desktop-name$' "${directory}/dnm.bash"; } \
        || die "completions/dnm.bash does not register both dnm and desktop-name"
    # Like the binary (security plan S7), the scripts must not carry the build folder, home folder or user name.
    local needle
    for needle in "$repository_root" "$HOME" "$(id -un)"; do
        ! grep -rqF "$needle" "$directory" || die "a completion file contains the build folder, the home folder or the user name"
    done
    bash -n "${directory}/dnm.bash" || die "completions/dnm.bash is not valid bash"
    if command -v zsh >/dev/null; then
        { zsh -n "${directory}/_dnm" && zsh -n "${directory}/_desktop-name"; } || die "a zsh completion file is not valid zsh"
    fi
    log_result "completions: zsh (dnm, desktop-name) and bash files generated, registered and syntax-checked"
}

# Two casks (docs/RELEASING.md, "Dev track"). The release cask's version is <version>; @dev's is <version>,<n>, so a dev
# build of a version and that version's release differ and `brew upgrade` moves between them. @dev's url line has two
# forms, both interpolated from the version (Homebrew's audit treats a literal url as unversioned).
dev_cask_release_url="https://github.com/${release_repository}/releases/download/v#{version.csv.first}/desktop-name-manager-#{version.csv.first}-arm64.zip"
dev_cask_dev_url="https://github.com/${release_repository}/releases/download/dev-#{version.csv.first}-#{version.csv.second}/desktop-name-manager-#{version.csv.first}-#{version.csv.second}-arm64.zip"
# The SHA-256 the casks get: of the asset downloaded back from the published release (set by the cask stage).
cask_sha256=""
# Which cask the cask stage uninstalled from this Mac for its test, so the reinstall stage puts back that one.
removed_cask_record="${repository_root}/build.noindex/release-artifacts/cask-removed-for-test"

# render_cask <template> <output> <cask version> [<url>]: a cask from its template, with dnm's own Accessibility note.
render_cask() {
    local template=$1 output=$2 cask_version=$3 url=${4:-} scope
    # The Accessibility note shown by dnm itself (security plan S1).
    scope="$(sed -n 's/.*public static let accessibilityScope = "\(.*\)"$/\1/p' Sources/DesktopNameCore/Operations/About.swift)"
    [[ -n "$scope" ]] || die "cannot read About.accessibilityScope for the cask caveats"
    [[ -n "$cask_sha256" ]] || die "no SHA-256 of the published download to put in the cask"
    SCOPE="$scope" SHA="$cask_sha256" VERSION="$cask_version" URL="$url" \
        perl -0pe 's/\@ACCESSIBILITY_SCOPE\@/$ENV{SCOPE}/g; s/\@SHA256\@/$ENV{SHA}/g; s/\@VERSION\@/$ENV{VERSION}/g;
                   s/\@URL\@/$ENV{URL}/g' \
        "$template" >"$output"
    if grep -q '^ *zap ' "$output"; then die "$(basename "$output") must not have a zap stanza"; fi
    if grep -q '@[A-Z0-9_]*@' "$output"; then die "$(basename "$output") still has a placeholder"; fi
}

# The build number in a @dev cask's version (<version>,<n>), or nothing.
dev_cask_build() {
    sed -n 's/^[[:space:]]*version "[^",]*,\([0-9][0-9]*\)".*/\1/p' "$1" | head -n 1
}

brew_has_trust() { brew help trust >/dev/null 2>&1; }

# The casks of dnm installed on this Mac, one per line: the Caskroom has a folder for each installed cask's name.
# Homebrew matches an installed cask to a tap by name only, so this is the same whichever tap holds it.
installed_cask_tokens() {
    local caskroom token
    caskroom="$(brew --caskroom)"
    for token in "$cask_token" "$dev_cask_token"; do
        if [[ -d "${caskroom}/${token}" ]]; then printf '%s\n' "$token"; fi
    done
}

any_cask_installed() { [[ -n "$(installed_cask_tokens)" ]]; }

cask_installed_at_start=false
cask_uninstalled_for_test=false

# The temporary tap is trusted only while it exists (Homebrew 7 loads casks only from trusted taps), and Homebrew
# refuses to untap one it no longer trusts, so it is untapped first and untrusted after. Untapping with --force also
# UNINSTALLS any installed cask of the same name (it is matched to the tap by name): that is wanted for the test's
# own install, but never for the user's real installation, so in that case the tap is left in place and said so.
remove_temporary_tap() {
    if "$cask_installed_at_start" && ! "$cask_uninstalled_for_test" && any_cask_installed; then
        print_colored "$COLOR_YELLOW" "Left the temporary tap ${temporary_tap} in place: untapping it would uninstall the installed dnm. Remove it later by deleting its folder, $(brew --repository "$temporary_tap"), then: brew untrust --tap ${temporary_tap} (never brew untap --force while dnm is installed)."
        return 0
    fi
    brew untap --force "$temporary_tap" >/dev/null 2>&1 || true
    if brew_has_trust; then brew untrust --tap "$temporary_tap" >/dev/null 2>&1 || true; fi
}

# The files the cask installs for shell completions (spec 007), under the Homebrew prefix, one per line.
completion_files() {
    local prefix
    prefix="$(brew --prefix)"
    printf '%s\n' "${prefix}/share/zsh/site-functions/_dnm" "${prefix}/share/zsh/site-functions/_desktop-name" "${prefix}/etc/bash_completion.d/dnm"
}

# The cask stage's exit: tidy up, and if it failed after removing the installed dnm, say how to get it back.
cask_stage_exit() {
    local exit_status=$?
    remove_temporary_tap
    if "$cask_uninstalled_for_test" && ((exit_status != 0)); then
        print_colored "$COLOR_RED" "The cask test failed after dnm was uninstalled from this Mac. To get it back: brew install --cask ${published_tap}/$(cat "$removed_cask_record" 2>/dev/null || printf '%s' "$cask_token")"
    fi
    cleanup
}

stage_cask() {
    local written_note="Casks/${dev_cask_token}.rb"
    "$dev" || written_note="Casks/${cask_token}.rb and Casks/${dev_cask_token}.rb"
    require_go "audit ${written_note} and test ${published_cask} in a temporary local tap (${temporary_tap}), then write ${written_note} into the tap clone given with --tap"
    require_command brew
    require_command gh
    [[ -n "$tap_directory" && -f "${tap_directory}/Casks/${cask_token}.rb" ]] \
        || die "--tap must name the local clone of the tap (a folder with Casks/${cask_token}.rb)"
    # The test below installs and then uninstalls a cask of dnm, which would remove an installation of dnm from this Mac
    # (it did, for 0.1.1), and the two casks conflict with each other. Refuse unless --uninstall-first says that is
    # intended; the reinstall stage puts the removed cask back once the tap is pushed.
    local installed_tokens
    installed_tokens="$(installed_cask_tokens)"
    [[ -n "$installed_tokens" ]] && cask_installed_at_start=true
    [[ "$installed_tokens" != *$'\n'* ]] \
        || die "both ${cask_token} and ${dev_cask_token} are installed, which their conflicts_with should prevent: uninstall one first"
    # A record left by a failed run is kept when nothing is installed: it names the cask that run removed, which the
    # reinstall stage still has to put back. Uninstalling a cask below writes a new record.
    if "$cask_installed_at_start" && ! "$uninstall_first"; then
        die "${installed_tokens} is installed on this Mac, and the cask test would uninstall it. Run this stage again with --uninstall-first, push the tap, then run the reinstall stage."
    fi
    # brew puts the app in /Applications and refuses to replace one it did not install.
    local applications_directory="/Applications"
    if [[ -e "${applications_directory}/${app_name}" ]] && ! "$cask_installed_at_start"; then
        die "${applications_directory}/${app_name} exists and was not installed by the cask: move it aside for the cask test"
    fi
    local is_draft
    is_draft="$(gh release view "$tag" --repo "$release_repository" --json isDraft -q .isDraft 2>/dev/null || printf 'missing')"
    [[ "$is_draft" == "false" ]] || die "${tag} is not published yet: the cask must point at a public download"
    if "$dev"; then
        [[ "$(gh release view "$tag" --repo "$release_repository" --json isPrerelease -q .isPrerelease)" == "true" ]] \
            || die "${tag} is not a pre-release: a dev build must not look like a release"
    fi
    # The casks' SHA-256 is of the asset downloaded back from the release, never of the local file (docs/RELEASING.md);
    # it must also be the zip that was notarized and verified here.
    local downloaded="${temporary_directory}/published"
    gh release download "$tag" --repo "$release_repository" --pattern "$zip_name" --dir "$downloaded" \
        || die "could not download ${zip_name} from the release ${tag}"
    cask_sha256="$(shasum -a 256 "${downloaded}/${zip_name}" | awk '{print $1}')"
    [[ "$cask_sha256" == "$(recorded_sha256)" ]] || die "the published ${zip_name} does not match the recorded SHA-256"
    log_result "the published ${zip_name} matches the recorded SHA-256"

    local rendered="${artifact_directory}/casks" written_files=()
    rm -rf "$rendered"
    mkdir -p "$rendered"
    if ! "$dev"; then
        render_cask "packaging/${cask_token}.rb.template" "${rendered}/${cask_token}.rb" "$version"
        written_files+=("${cask_token}.rb")
    fi
    # @dev never moves to a lower build number: a newer dev build stays until a newer release replaces it.
    local tap_dev_cask="${tap_directory}/Casks/${dev_cask_token}.rb" current_build=""
    [[ -f "$tap_dev_cask" ]] && current_build="$(dev_cask_build "$tap_dev_cask")"
    if [[ -n "$current_build" ]] && ((10#$current_build > 10#$build_number)); then
        "$dev" && die "Casks/${dev_cask_token}.rb already holds build ${current_build}, newer than ${build_number}"
        print_colored "$COLOR_YELLOW" "Casks/${dev_cask_token}.rb holds build ${current_build}, newer than this release's ${build_number}: left as it is."
        log_result "left Casks/${dev_cask_token}.rb at build ${current_build}, newer than this release"
    else
        local url="$dev_cask_release_url"
        "$dev" && url="$dev_cask_dev_url"
        render_cask "packaging/${dev_cask_token}.rb.template" "${rendered}/${dev_cask_token}.rb" "${version},${build_number}" "$url"
        written_files+=("${dev_cask_token}.rb")
    fi

    # FR-011: audit and test from a local copy before anything reaches the tap. Every cask of the tap goes into the
    # temporary tap, with its audit exceptions: brew fails a tap whose pre-release allowlist names a cask it does not
    # have, and the two casks name each other in conflicts_with. Only the casks written here are audited.
    remove_temporary_tap
    if [[ -d "$(brew --repository "$temporary_tap")" ]]; then
        die "the temporary tap ${temporary_tap} is left from an earlier run and dnm is installed: delete its folder, $(brew --repository "$temporary_tap"), then run brew untrust --tap ${temporary_tap} (never brew untap --force: it would uninstall dnm), and run this stage again"
    fi
    brew tap-new --no-git "$temporary_tap" >/dev/null
    trap 'cask_stage_exit' EXIT
    if brew_has_trust; then brew trust --tap "$temporary_tap" >/dev/null; fi
    local local_tap file audit_tokens=()
    local_tap="$(brew --repository "$temporary_tap")"
    mkdir -p "${local_tap}/Casks"
    cp "${tap_directory}"/Casks/*.rb "${local_tap}/Casks/"
    if [[ -d "${tap_directory}/audit_exceptions" ]]; then
        cp -R "${tap_directory}/audit_exceptions" "${local_tap}/"
    fi
    for file in "${written_files[@]}"; do
        cp "${rendered}/${file}" "${local_tap}/Casks/${file}"
        audit_tokens+=("${temporary_tap}/${file%.rb}")
    done
    # --strict and --online (the download, checksum and livecheck work), but not --new: that applies Homebrew's own
    # cask repository's acceptance rules, such as a minimum number of GitHub stars, which a personal tap does not need.
    brew audit --cask --strict --online "${audit_tokens[@]}"
    log_result "brew audit --cask --strict --online passed for ${written_files[*]}"

    # The audit and the downloads have passed, so only now is an installation removed (the test installs a cask of dnm,
    # which collides with it).
    if "$cask_installed_at_start"; then
        print_colored "$COLOR_BRIGHTYELLOW" "Uninstalling ${installed_tokens} for the test (--uninstall-first); the reinstall stage restores it."
        mkdir -p "$(dirname "$removed_cask_record")"
        printf '%s\n' "$installed_tokens" >"$removed_cask_record"
        brew uninstall --cask "${published_tap}/${installed_tokens}"
        cask_uninstalled_for_test=true
        log_result "uninstalled ${installed_tokens} from this Mac for the cask test; run the reinstall stage after the tap is pushed"
    fi
    # The install test needs each cask name in one tap only: the two casks name each other in conflicts_with without a
    # tap, and brew refuses a name that two taps hold. The audit is done, so keep only the cask under test.
    find "${local_tap}/Casks" -name '*.rb' ! -name "${published_cask}.rb" -delete
    rm -rf "${local_tap}/audit_exceptions"
    brew install --cask "${temporary_tap}/${published_cask}"
    local prefix main_version alias_version
    prefix="$(brew --prefix)"
    # Shell completions (spec 007): installed with the cask, and gone with it.
    local completion_paths=() completion_path missing_completions="" leftover_completions=""
    while IFS= read -r completion_path; do completion_paths+=("$completion_path"); done < <(completion_files)
    for completion_path in "${completion_paths[@]}"; do
        [[ -e "$completion_path" ]] || missing_completions+=" ${completion_path}"
    done
    main_version="$("${prefix}/bin/dnm" --version)"
    alias_version="$("${prefix}/bin/desktop-name" --version)"
    local installed_app="${applications_directory}/${app_name}" app_problem=""
    if [[ ! -d "$installed_app" ]]; then
        app_problem="the app is not in ${applications_directory}"
    elif ! codesign --verify --deep --strict "$installed_app" 2>/dev/null; then
        app_problem="the installed app's signature does not verify"
    elif [[ "$(plutil -extract CFBundleShortVersionString raw -o - "${installed_app}/Contents/Info.plist")" != "$version" \
        || "$(plutil -extract CFBundleVersion raw -o - "${installed_app}/Contents/Info.plist")" != "$build_number" ]]; then
        app_problem="the installed app does not carry ${version} build ${build_number}"
    elif [[ "$("${installed_app}/Contents/Helpers/dnm" --version)" != "$release_display" ]]; then
        app_problem="the dnm inside the installed app does not report ${release_display}"
    fi
    brew uninstall --cask "${temporary_tap}/${published_cask}"
    [[ -z "$app_problem" ]] || die "after a local install, ${app_problem}"
    [[ ! -e "$installed_app" ]] || die "uninstalling left the app behind"
    [[ "$main_version" == "$release_display" && "$alias_version" == "$release_display" ]] \
        || die "after a local install, dnm reports ${main_version} and desktop-name ${alias_version}, not ${release_display}"
    [[ ! -e "${prefix}/bin/dnm" && ! -e "${prefix}/bin/desktop-name" ]] || die "uninstalling left dnm or desktop-name behind"
    for completion_path in "${completion_paths[@]}"; do
        [[ ! -e "$completion_path" && ! -L "$completion_path" ]] || leftover_completions+=" ${completion_path}"
    done
    [[ -z "$missing_completions" ]] || die "installing the cask did not put these completion files in place:${missing_completions}"
    [[ -z "$leftover_completions" ]] || die "uninstalling left these completion files behind:${leftover_completions}"
    log_result "local install of ${published_cask} (the app in /Applications, signed, ${version} build ${build_number}; dnm and desktop-name report ${release_display}), completion files in place and uninstall passed"
    remove_temporary_tap

    local add_paths=() commit_message="desktop-name-manager ${version}"
    "$dev" && commit_message="${dev_cask_token} ${version},${build_number}"
    for file in "${written_files[@]}"; do
        cp "${rendered}/${file}" "${tap_directory}/Casks/${file}"
        add_paths+=("Casks/${file}")
    done
    log_result "wrote ${add_paths[*]} into the tap clone (not pushed)"
    print_colored "$COLOR_GREEN" "Review, then commit and push the tap yourself:"
    print_colored "$COLOR_GREEN" "  git -C '${tap_directory}' diff"
    print_colored "$COLOR_GREEN" "  git -C '${tap_directory}' add ${add_paths[*]}"
    print_colored "$COLOR_GREEN" "  git -C '${tap_directory}' commit -m '${commit_message}'"
    print_colored "$COLOR_GREEN" "  git -C '${tap_directory}' push"
}

# Put back the cask the cask stage uninstalled: wait until the tap serves this build (a push is not visible at once; the
# first install after the 0.1.2 push got 0.1.1), install or upgrade, and check what a user sees. The track this Mac is on
# never changes here: if the cask stage removed the other track's cask (a release-track Mac, after a dev build's
# cask stage), that one is put back, as the tap serves it.
stage_reinstall() {
    require_command brew
    local token="$published_cask"
    if [[ -s "$removed_cask_record" ]]; then
        token="$(cat "$removed_cask_record")"
    elif "$dev"; then
        # Nothing was removed: installing @dev now would put this Mac on the dev track, which is a choice of its own.
        print_colored "$COLOR_YELLOW" "The cask stage removed no cask from this Mac, so there is nothing to put back. To follow dev builds here, see \"Dev builds\" in the README."
        return 0
    fi
    [[ "$token" == "$cask_token" || "$token" == "$dev_cask_token" ]] \
        || die "${removed_cask_record#"${repository_root}"/} names an unknown cask: ${token}"
    local other_token="$dev_cask_token"
    [[ "$token" == "$dev_cask_token" ]] && other_token="$cask_token"
    [[ -z "$(installed_cask_tokens | grep -xF "$other_token" || true)" ]] \
        || die "${other_token} is installed on this Mac; reinstall does not switch tracks (see the README's \"Dev builds\")"
    # The cask is put back at this build when the cask stage wrote it (a release writes @dev too, so a dev-track Mac
    # moves on to the release): wait for the tap to serve that version, then check it. A cask the stage did not write
    # (the release cask, after a dev build) is put back as the tap serves it.
    local this_build=false expected_cask_version="" rendered_cask="${artifact_directory}/casks/${token}.rb"
    if [[ -f "$rendered_cask" ]]; then
        this_build=true
        expected_cask_version="$(sed -n 's/^[[:space:]]*version "\([^"]*\)".*/\1/p' "$rendered_cask" | head -n 1)"
        [[ -n "$expected_cask_version" ]] || die "no version in ${rendered_cask#"${repository_root}"/}"
    fi
    require_go "install or upgrade ${token} from the tap on this Mac"
    local tap_cask="${published_tap}/${token}" served="" attempt
    if "$this_build"; then
        for attempt in 1 2 3 4 5 6 7 8 9 10 11 12; do
            brew update >/dev/null 2>&1 || true
            # The first line is "<name>: <version>", or "<name>: <installed> → <available>" when an upgrade is pending:
            # take the last version (with its ",<n>" for @dev).
            # (|| true: a tap that does not serve the cask yet is a reason to wait, not to stop under pipefail.)
            served="$(brew info --cask "$tap_cask" 2>/dev/null | sed -n 1p | { grep -oE '[0-9]+\.[0-9]+\.[0-9]+(,[0-9]+)?' || true; } | tail -n 1)"
            [[ "$served" == "$expected_cask_version" ]] && break
            print_colored "$COLOR_YELLOW" "The tap serves ${served:-nothing} for ${token} (waiting for ${expected_cask_version}; try ${attempt} of 12)..."
            sleep 10
        done
        [[ "$served" == "$expected_cask_version" ]] || die "the tap does not serve ${token} ${expected_cask_version} after two minutes: is the tap pushed?"
    else
        brew update >/dev/null 2>&1 || true
    fi
    local installed="" version_folder
    # The installed version is the (last) version folder of the cask in the Caskroom; the glob skips ".metadata".
    for version_folder in "$(brew --caskroom)/${token}"/*/; do
        [[ -d "$version_folder" ]] && installed="$(basename "$version_folder")"
    done
    if [[ -z "$installed" ]]; then
        brew install --cask "$tap_cask"
    elif "$this_build" && [[ "$installed" != "$expected_cask_version" ]]; then
        brew upgrade --cask "$tap_cask"
    fi
    local prefix reported alias_reported completion_file
    prefix="$(brew --prefix)"
    reported="$("${prefix}/bin/dnm" --version)"
    alias_reported="$("${prefix}/bin/desktop-name" --version)"
    [[ "$reported" == "$alias_reported" ]] || die "after the reinstall, dnm reports ${reported} but desktop-name ${alias_reported}"
    if "$this_build"; then
        [[ "$reported" == "$release_display" ]] || die "after the reinstall, dnm reports ${reported}, not ${release_display}"
        [[ "$(plutil -extract CFBundleShortVersionString raw -o - "/Applications/${app_name}/Contents/Info.plist" 2>/dev/null)" == "$version" \
            && "$(plutil -extract CFBundleVersion raw -o - "/Applications/${app_name}/Contents/Info.plist" 2>/dev/null)" == "$build_number" ]] \
            || die "after the reinstall, the app in /Applications is not ${version} build ${build_number}"
    fi
    while IFS= read -r completion_file; do
        [[ -e "$completion_file" ]] || die "after the reinstall, ${completion_file} is not in place"
    done < <(completion_files)
    rm -f "$removed_cask_record"
    log_result "reinstall: ${token} from the tap; dnm reports ${reported}, the app is in /Applications, completion files in place"
}

stage_record() {
    [[ -s "$procedure_log" ]] || die "no procedure log for ${version}: no stage has run since the last record"
    # Safe to run again after a failure part-way: the log is appended only once, and the version moves only once.
    local last_logged
    last_logged="$(tail -n 1 "$procedure_log")"
    if ! grep -qxF -- "$last_logged" "$gate_record"; then
        cat "$procedure_log" >>"$gate_record"
    fi
    # The release is out: from here on, builds are of the next version. The build number is the odometer's and has
    # no tie to the version; the next build adds one. `just bump <segment>` changes the version again if the next one is not a revision. Stages run
    # after this one (through `just publish`) name the next version.
    if [[ "$(source_version)" == "$version" ]]; then
        "${repository_root}/scripts/bump-version.sh" revision
    fi
    : >"$procedure_log"
    git add Version.xcconfig "${gate_record#"${repository_root}"/}"
    git diff --cached --quiet || git commit -q -m "chore: start $(source_version)

- record the ${version} procedure log in the gate record
- start $(source_version) as the target in Version.xcconfig"
    print_colored "$COLOR_GREEN" "Recorded the ${version} procedure log in ${gate_record#"${repository_root}"/} and started $(source_version) in Version.xcconfig (committed)."
}

# --- Main ------------------------------------------------------------------------------------------

if "$dry_run" && [[ "$stage" != "check" && "$stage" != "build" ]]; then
    print_colored "$COLOR_YELLOW" "Dry run: ${stage} would run after check and build; it sends something outside this Mac, so it is not run."
    exit 0
fi

if "$dev"; then
    print_colored "$COLOR_BRIGHTYELLOW" "Dev build ${tag}: ${stage}${dry_run_note}"
else
    print_colored "$COLOR_BRIGHTYELLOW" "Release ${version}: ${stage}${dry_run_note}"
fi
"stage_${stage}"
