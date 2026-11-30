#!/usr/bin/env bash
#
# The release procedure for the dnm command-line tool (spec 005, contracts/release-procedure.md).
# Runs on the maintainer's Mac, one stage at a time:
#
#   check -> build -> notarize -> verify -> push -> draft -> publish -> cask -> reinstall -> record
#
# `just release` prepares a release of the version in Version.xcconfig first (new build number, notes,
# "Release X build N" commit, signed tag), `just publish <stage>` runs these stages for it, and `record`
# finally moves Version.xcconfig to the next revision.
#
# Nothing is published, pushed or changed in the tap unless that stage is run with --go. Credentials come
# from the environment (DNM_SIGNING_IDENTITY, DNM_NOTARY_PROFILE) or the local, git-ignored Secrets.xcconfig
# (SIGNING_IDENTITY, NOTARY_PROFILE); the identity can also be found in the keychain. They are never printed.
#
# Usage: scripts/release.sh <version> <stage> [--dry-run] [--go] [--tap DIR] [--uninstall-first] [--help]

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
real_cask="inquinity/tap/desktop-name-manager"
stages="check build notarize verify push draft publish cask reinstall record"

version=""
stage=""
dry_run=false
go=false
uninstall_first=false
tap_directory=""
temporary_directory=""
unmet_gates=0

usage() {
    print_colored "$COLOR_YELLOW" "Usage: scripts/release.sh <version> <stage> [--dry-run] [--go] [--tap DIR] [--uninstall-first] [--help]"
    print_colored "$COLOR_YELLOW" "Stages, in order: ${stages}"
    print_colored "$COLOR_YELLOW" "  check     the gates (clean tree, signed tag on HEAD, version, tests, outskirts, live checks, reviews)"
    print_colored "$COLOR_YELLOW" "  build     release build, binary checks, signing, zip and SHA-256"
    print_colored "$COLOR_YELLOW" "  notarize  submit the zip to Apple and wait (up to 30 minutes)"
    print_colored "$COLOR_YELLOW" "  verify    run a quarantined copy as a user's Mac would; compare the checksum"
    print_colored "$COLOR_YELLOW" "  push      push main and the tag to origin (needs --go)"
    print_colored "$COLOR_YELLOW" "  draft     create a draft GitHub release (needs --go)"
    print_colored "$COLOR_YELLOW" "  publish   make the draft public (needs --go)"
    print_colored "$COLOR_YELLOW" "  cask      test the cask in a temporary local tap, write it into --tap DIR (needs --go); never pushes"
    print_colored "$COLOR_YELLOW" "  reinstall put the cask back on this Mac from the tap, once the tap serves this version (needs --go)"
    print_colored "$COLOR_YELLOW" "  record    append the procedure log to the gate record and start the next revision"
    print_colored "$COLOR_YELLOW" "  --uninstall-first  with cask: uninstall the cask installed on this Mac for the test (reinstall restores it)"
    print_colored "$COLOR_YELLOW" "  --dry-run  with check or build: list every unmet gate, sign ad hoc if no identity is set, send nothing"
    print_colored "$COLOR_YELLOW" "Credentials: DNM_SIGNING_IDENTITY / DNM_NOTARY_PROFILE, or SIGNING_IDENTITY / NOTARY_PROFILE in the"
    print_colored "$COLOR_YELLOW" "git-ignored Secrets.xcconfig; the keychain's only Developer ID identity is used if none is set. Never printed."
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

tag="v${version}"
# The release commit holds the build number. A `just build` after `just release` moves the one in the working
# tree, so read it from HEAD; the build stage refuses such a tree outright.
build_number="$(git -C "$repository_root" show HEAD:Version.xcconfig \
    | awk -F' *= *' '$1 == "CURRENT_PROJECT_VERSION" { print $2; exit }')"
[[ "$build_number" =~ ^[0-9]+$ ]] || die "no build number in Version.xcconfig at HEAD"
# What a release build of this version prints for --version.
release_display="${version} build ${build_number}"
release_subject="Release ${version} build ${build_number}"
notes_file="${repository_root}/docs/release-notes/${version}.md"
artifact_directory="${repository_root}/build.noindex/release-artifacts/${version}"
zip_name="desktop-name-manager-${version}-arm64.zip"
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

[[ -f "$gate_record" ]] || die "no gate record for ${version}: create ${gate_record#"${repository_root}"/} first"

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
    ! awk '/^## Maintainer gates/{inside=1; next} /^## /{inside=0} inside' "$gate_record" | grep -q '^- \[ \]'
}

# A value from the local, git-ignored Secrets.xcconfig (the sibling project's file name), or nothing.
local_secret() {
    local secrets="${repository_root}/Secrets.xcconfig"
    [[ -f "$secrets" ]] || return 0
    awk -F' *= *' -v key="$1" '$1 == key { print $2; exit }' "$secrets"
}

# The signing identity: DNM_SIGNING_IDENTITY, else SIGNING_IDENTITY in Secrets.xcconfig, else the keychain's only
# "Developer ID Application" identity. Never printed.
resolve_signing_identity() {
    [[ -n "${DNM_SIGNING_IDENTITY:-}" ]] && return 0
    DNM_SIGNING_IDENTITY="$(local_secret SIGNING_IDENTITY)"
    if [[ -z "$DNM_SIGNING_IDENTITY" ]]; then
        local identities
        identities="$(security find-identity -v -p codesigning 2>/dev/null | sed -n 's/.*"\(Developer ID Application: .*\)"$/\1/p' | sort -u)"
        [[ "$(grep -c . <<<"$identities")" == "1" ]] && DNM_SIGNING_IDENTITY="$identities"
    fi
    return 0
}

# The notary profile: DNM_NOTARY_PROFILE, else NOTARY_PROFILE in Secrets.xcconfig. Never printed.
resolve_notary_profile() {
    [[ -n "${DNM_NOTARY_PROFILE:-}" ]] && return 0
    DNM_NOTARY_PROFILE="$(local_secret NOTARY_PROFILE)"
    return 0
}

signing_identity_usable() {
    resolve_signing_identity
    [[ -n "${DNM_SIGNING_IDENTITY:-}" ]] || return 1
    security find-identity -v -p codesigning 2>/dev/null | grep -qF "$DNM_SIGNING_IDENTITY"
}

notary_profile_usable() {
    resolve_notary_profile
    [[ -n "${DNM_NOTARY_PROFILE:-}" ]] || return 1
    xcrun notarytool history --keychain-profile "$DNM_NOTARY_PROFILE" >/dev/null 2>&1
}

# --- Stages ----------------------------------------------------------------------------------------

stage_check() {
    require_command gh
    require_command just
    gate "the working tree is clean" tree_is_clean
    gate "${tag} is a signed, annotated tag on HEAD" tag_is_signed_on_head
    gate "${version} is the version in Version.xcconfig (found $(source_version))" version_matches_source
    gate "HEAD is the release commit \"${release_subject}\"" head_is_release_commit
    gate "docs/release-notes/${version}.md exists" release_notes_exist
    if "$dry_run"; then
        print_colored "$COLOR_YELLOW" "SKIP  no GitHub release ${tag} yet (dry run: not asked)"
    else
        gate "no GitHub release ${tag} exists yet" version_is_unreleased
    fi
    gate "live checks are recorded for macOS 27" live_checks_recorded
    gate "Acknowledgements.md is up to date (license check)" acknowledgements_current
    gate "every maintainer gate in ${gate_record#"${repository_root}"/} is checked" maintainer_gates_checked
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
        signing_identity="$DNM_SIGNING_IDENTITY"
    else
        die "no usable signing identity: set DNM_SIGNING_IDENTITY or SIGNING_IDENTITY in Secrets.xcconfig (needed when the keychain has no single Developer ID Application identity)"
    fi

    # A release stamp needs a clean tree and the signed tag on HEAD (check said so, but a commit since then would
    # otherwise be signed and notarized, and only push would notice); a dry run on a dirty tree builds an interim
    # stamp instead.
    if ! "$dry_run"; then
        tree_is_clean || die "the working tree is not clean (a \`just build\` since \`just release\` moves the build number): run git checkout Version.xcconfig and retry, and build nothing else until the record stage (the next build would reuse that number)"
        tag_is_signed_on_head || die "${tag} is not a signed tag on HEAD: run the check stage again"
    fi
    local stamp_option="--release" expected_version="$release_display"
    if "$dry_run" && ! tree_is_clean; then
        stamp_option=""
        expected_version=""
        print_colored "$COLOR_YELLOW" "Dirty tree: building with an interim stamp for the dry run."
    fi
    # Captured first, so a refused stamp stops the stage with its own message.
    local stamp_output stamp_flags=() stamp_flag
    stamp_output="$(scripts/build-stamp.sh ${stamp_option:+"$stamp_option"})" || die "the build stamp was refused (see above)"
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
    log_result "built dnm ${reported_version} for $(lipo -archs "$binary") and the app"
    generate_completion_files "$binary" "$payload"

    # Security plan S7: no build folder, home folder or user name inside either executable.
    local leaked="" executable
    for executable in "$binary" "$app_binary"; do
        for needle in "$repository_root" "$HOME" "$(id -un)"; do
            if strings -a "$executable" | grep -qF "$needle"; then leaked="yes"; fi
        done
    done
    [[ -z "$leaked" ]] || die "an executable contains the build folder, the home folder or the user name"
    log_result "no build folder, home folder or user name in dnm or the app"

    # Only system libraries, and none for networking or private frameworks (the linkage test's rules).
    local libraries
    for executable in "$binary" "$app_binary"; do
        libraries="$(otool -L "$executable" | tail -n +2 | awk '{print $1}')"
        if grep -vE '^(/usr/lib/|/System/Library/Frameworks/)' <<<"$libraries" | grep -q .; then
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
    local contents expected
    contents="$(zipinfo -1 "$zip_path" | grep -v '/$' | sort | tr '\n' ';')"
    expected="$(cd "$payload" && find . -type f | sed 's|^\./||' | sort | tr '\n' ';')"
    [[ "$contents" == "$expected" ]] || die "the zip does not hold exactly the payload folder's files"
    ! zipinfo -1 "$zip_path" | grep -qE '(^|/)(\._|\.DS_Store)' || die "the zip holds resource-fork or Finder files"
    (cd "$artifact_directory" && shasum -a 256 "$zip_name" >"${zip_name}.sha256")
}

stage_notarize() {
    require_file "$zip_path" build
    notary_profile_usable || die "no usable notary profile: set NOTARY_PROFILE in Secrets.xcconfig (or DNM_NOTARY_PROFILE), naming a notarytool keychain profile that can sign in"
    print_colored "$COLOR_BRIGHTYELLOW" "Submitting ${zip_name} to Apple's notary service (waiting up to 30 minutes)..."
    local result="${artifact_directory}/notarization.json"
    xcrun notarytool submit "$zip_path" --keychain-profile "$DNM_NOTARY_PROFILE" --wait --timeout 30m \
        --output-format json >"$result" || true
    local status submission
    status="$(plutil -extract status raw -o - "$result" 2>/dev/null || printf 'unknown')"
    submission="$(plutil -extract id raw -o - "$result" 2>/dev/null || printf 'unknown')"
    if [[ "$status" != "Accepted" ]]; then
        if [[ "$submission" != "unknown" ]]; then
            xcrun notarytool log "$submission" --keychain-profile "$DNM_NOTARY_PROFILE" || true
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
    local notes="${artifact_directory}/release-notes.md" sha
    sha="$(recorded_sha256)"
    [[ -s "$notes_file" ]] || die "docs/release-notes/${version}.md is missing: run just release first"
    local body toolchain commit
    # The composed notes without their title (GitHub shows the release title).
    body="$(sed '1{/^# /d;}' "$notes_file" | sed '/./,$!d')"
    toolchain="$(swift --version 2>&1 | head -n 1)"
    commit="$(git rev-parse --short "${tag}^{commit}")"
    NOTES="$body" TOOLCHAIN="$toolchain" COMMIT="$commit" SHA="$sha" VERSION="$version" BUILD="$build_number" \
        perl -0pe 's/\@NOTES\@/$ENV{NOTES}/g; s/\@TOOLCHAIN\@/$ENV{TOOLCHAIN}/g; s/\@COMMIT\@/$ENV{COMMIT}/g;
                   s/\@SHA256\@/$ENV{SHA}/g; s/\@BUILD\@/$ENV{BUILD}/g; s/\@VERSION\@/$ENV{VERSION}/g' \
        packaging/release-notes.md.template >"$notes"
    printf "%s" "$notes"
}

stage_push() {
    require_go "push main and the tag ${tag} to origin"
    tag_is_signed_on_head || die "${tag} is not a signed tag on HEAD: run just release first"
    [[ "$(git rev-parse --abbrev-ref HEAD)" == "main" ]] || die "not on main"
    git push origin main
    git push origin "$tag"
    log_result "pushed main and ${tag} to origin"
}

stage_draft() {
    require_go "create a DRAFT release ${tag} on ${release_repository} with ${zip_name} and its .sha256 (not public)"
    require_command gh
    require_file "$zip_path" build
    grep -q "Accepted" "${artifact_directory}/notarization.json" 2>/dev/null || die "the zip is not notarized: run notarize and verify first"
    [[ "$(cat "${artifact_directory}/notarized.sha256" 2>/dev/null)" == "$(recorded_sha256)" ]] \
        || die "this zip is not the one that was notarized and stapled: run build, notarize and verify again"
    [[ "$(cat "${artifact_directory}/verified.sha256" 2>/dev/null)" == "$(recorded_sha256)" ]] \
        || die "this zip was not verified: run verify first"
    local notes
    notes="$(render_release_notes)"
    gh release create "$tag" "$zip_path" "${zip_path}.sha256" --repo "$release_repository" --draft --verify-tag \
        --title "Desktop Name Manager ${version}" --notes-file "$notes"
    log_result "draft release ${tag} created"
}

stage_publish() {
    require_go "check the draft ${tag}'s download against the recorded SHA-256, then make the release PUBLIC"
    require_command gh
    local is_draft
    is_draft="$(gh release view "$tag" --repo "$release_repository" --json isDraft -q .isDraft 2>/dev/null)" \
        || die "there is no release ${tag}: run draft first"
    [[ "$is_draft" == "true" ]] || die "${tag} is already published"
    local downloaded="${temporary_directory}/downloaded"
    gh release download "$tag" --repo "$release_repository" --pattern "$zip_name" --dir "$downloaded"
    [[ "$(shasum -a 256 "${downloaded}/${zip_name}" | awk '{print $1}')" == "$(recorded_sha256)" ]] \
        || die "the draft's ${zip_name} does not match the recorded SHA-256"
    gh release edit "$tag" --repo "$release_repository" --draft=false --verify-tag
    log_result "release ${tag} published"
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

render_cask() {
    local cask="${artifact_directory}/desktop-name-manager.rb" scope
    # The Accessibility note shown by dnm itself (security plan S1).
    scope="$(sed -n 's/.*public static let accessibilityScope = "\(.*\)"$/\1/p' Sources/DesktopNameCore/Operations/About.swift)"
    [[ -n "$scope" ]] || die "cannot read About.accessibilityScope for the cask caveats"
    SCOPE="$scope" SHA="$(recorded_sha256)" VERSION="$version" \
        perl -0pe 's/\@ACCESSIBILITY_SCOPE\@/$ENV{SCOPE}/g; s/\@SHA256\@/$ENV{SHA}/g; s/\@VERSION\@/$ENV{VERSION}/g' \
        packaging/desktop-name-manager.rb.template >"$cask"
    grep -q '^ *zap ' "$cask" && die "the cask must not have a zap stanza"
    printf "%s" "$cask"
}

brew_has_trust() { brew help trust >/dev/null 2>&1; }

# True when some version of the cask is installed on this Mac (the Caskroom has a folder for its name). Homebrew
# matches an installed cask to a tap by name only, so this is the same whichever tap holds a cask of that name.
cask_is_installed() { [[ -d "$(brew --caskroom)/desktop-name-manager" ]]; }

cask_installed_at_start=false
cask_uninstalled_for_test=false

# The temporary tap is trusted only while it exists (Homebrew 7 loads casks only from trusted taps), and Homebrew
# refuses to untap one it no longer trusts, so it is untapped first and untrusted after. Untapping with --force also
# UNINSTALLS any installed cask of the same name (it is matched to the tap by name): that is wanted for the test's
# own install, but never for the user's real installation, so in that case the tap is left in place and said so.
remove_temporary_tap() {
    if "$cask_installed_at_start" && ! "$cask_uninstalled_for_test" && cask_is_installed; then
        print_colored "$COLOR_YELLOW" "Left the temporary tap ${temporary_tap} in place: untapping it would uninstall the installed dnm. Remove it later with: brew untap --force ${temporary_tap} (and brew untrust --tap ${temporary_tap})."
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
        print_colored "$COLOR_RED" "The cask test failed after dnm was uninstalled from this Mac. To get the published version back: brew install --cask inquinity/tap/desktop-name-manager"
    fi
    cleanup
}

stage_cask() {
    require_go "test the cask in a temporary local tap (${temporary_tap}), then write Casks/desktop-name-manager.rb into the tap clone given with --tap"
    require_command brew
    [[ -n "$tap_directory" && -d "${tap_directory}/Casks" ]] || die "--tap must name the local clone of the tap (a folder with Casks/)"
    # The test below installs and then uninstalls a cask with the same name, which would remove an installation
    # of dnm from this Mac (it did, for 0.1.1). Refuse unless --uninstall-first says that is intended; the
    # reinstall stage puts it back once the tap is pushed.
    local cask_installed=false
    cask_is_installed && cask_installed=true
    cask_installed_at_start=$cask_installed
    if "$cask_installed" && ! "$uninstall_first"; then
        die "desktop-name-manager is installed on this Mac, and the cask test would uninstall it. Run this stage again with --uninstall-first, push the tap, then run the reinstall stage."
    fi
    # brew puts the app in /Applications and refuses to replace one it did not install.
    local applications_directory="/Applications"
    if [[ -e "${applications_directory}/${app_name}" ]] && ! "$cask_installed"; then
        die "${applications_directory}/${app_name} exists and was not installed by the cask: move it aside for the cask test"
    fi
    local is_draft
    is_draft="$(gh release view "$tag" --repo "$release_repository" --json isDraft -q .isDraft 2>/dev/null || printf 'missing')"
    [[ "$is_draft" == "false" ]] || die "${tag} is not published yet: the cask must point at a public download"
    local cask
    cask="$(render_cask)"

    # FR-011: audit and test from a local copy before anything reaches the tap.
    remove_temporary_tap
    brew tap-new --no-git "$temporary_tap" >/dev/null
    trap 'cask_stage_exit' EXIT
    if brew_has_trust; then brew trust --tap "$temporary_tap" >/dev/null; fi
    local local_tap
    local_tap="$(brew --repository "$temporary_tap")"
    mkdir -p "${local_tap}/Casks"
    cp "$cask" "${local_tap}/Casks/desktop-name-manager.rb"
    # --strict and --online (the download, checksum and livecheck work), but not --new: that applies Homebrew's own
    # cask repository's acceptance rules, such as a minimum number of GitHub stars, which a personal tap does not need.
    brew audit --cask --strict --online "${temporary_tap}/desktop-name-manager"
    log_result "brew audit --cask --strict --online passed"

    # The audit and the downloads have passed, so only now is an installation removed (the test installs the cask under
    # its real name, which collides with it).
    if "$cask_installed"; then
        print_colored "$COLOR_BRIGHTYELLOW" "Uninstalling desktop-name-manager for the test (--uninstall-first); the reinstall stage restores it."
        brew uninstall --cask "$real_cask"
        cask_uninstalled_for_test=true
        log_result "uninstalled the cask installed on this Mac for the cask test; run the reinstall stage after the tap is pushed"
    fi
    brew install --cask "${temporary_tap}/desktop-name-manager"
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
        app_problem="the installed app does not carry ${release_display}"
    elif [[ "$("${installed_app}/Contents/Helpers/dnm" --version)" != "$release_display" ]]; then
        app_problem="the dnm inside the installed app does not report ${release_display}"
    fi
    brew uninstall --cask "${temporary_tap}/desktop-name-manager"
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
    log_result "local install (the app in /Applications, signed, ${release_display}; dnm and desktop-name report ${release_display}), completion files in place and uninstall passed"
    remove_temporary_tap

    cp "$cask" "${tap_directory}/Casks/desktop-name-manager.rb"
    log_result "wrote Casks/desktop-name-manager.rb into the tap clone (not pushed)"
    print_colored "$COLOR_GREEN" "Review, then commit and push the tap yourself:"
    print_colored "$COLOR_GREEN" "  git -C '${tap_directory}' diff"
    print_colored "$COLOR_GREEN" "  git -C '${tap_directory}' add Casks/desktop-name-manager.rb"
    print_colored "$COLOR_GREEN" "  git -C '${tap_directory}' commit -m 'desktop-name-manager ${version}'"
    print_colored "$COLOR_GREEN" "  git -C '${tap_directory}' push"
}

# Put the cask back on this Mac after the cask stage uninstalled it: wait until the tap serves this version (a push is
# not visible at once; the first install after the 0.1.2 push got 0.1.1), install or upgrade, and check what a user sees.
stage_reinstall() {
    require_go "install or upgrade desktop-name-manager ${version} from the tap on this Mac"
    require_command brew
    local tap_cask="inquinity/tap/desktop-name-manager" served="" attempt
    for attempt in 1 2 3 4 5 6 7 8 9 10 11 12; do
        brew update >/dev/null 2>&1 || true
        # The first line is "<name>: <version>", or "<name>: <installed> → <available>" when an upgrade is pending: take the last version.
        served="$(brew info --cask "$tap_cask" 2>/dev/null | sed -n 1p | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | tail -n 1)"
        [[ "$served" == "$version" ]] && break
        print_colored "$COLOR_YELLOW" "The tap serves ${served:-nothing} (waiting for ${version}; try ${attempt} of 12)..."
        sleep 10
    done
    [[ "$served" == "$version" ]] || die "the tap does not serve ${version} after two minutes: is the tap pushed?"
    local installed prefix reported alias_reported completion_file
    # The installed version is the (last) version folder of the cask in the Caskroom; the glob skips ".metadata".
    installed=""
    local version_folder
    for version_folder in "$(brew --caskroom)/desktop-name-manager"/*/; do
        [[ -d "$version_folder" ]] && installed="$(basename "$version_folder")"
    done
    if [[ -z "$installed" ]]; then
        brew install --cask "$tap_cask"
    elif [[ "$installed" != "$version" ]]; then
        brew upgrade --cask "$tap_cask"
    fi
    prefix="$(brew --prefix)"
    reported="$("${prefix}/bin/dnm" --version)"
    alias_reported="$("${prefix}/bin/desktop-name" --version)"
    [[ "$reported" == "$release_display" && "$alias_reported" == "$release_display" ]] \
        || die "after the reinstall, dnm reports ${reported} and desktop-name ${alias_reported}, not ${release_display}"
    [[ "$(plutil -extract CFBundleShortVersionString raw -o - "/Applications/${app_name}/Contents/Info.plist" 2>/dev/null)" == "$version" ]] \
        || die "after the reinstall, the app in /Applications is not ${version}"
    while IFS= read -r completion_file; do
        [[ -e "$completion_file" ]] || die "after the reinstall, ${completion_file} is not in place"
    done < <(completion_files)
    log_result "reinstall: dnm reports ${release_display} from the tap, the app is in /Applications, completion files in place"
}

stage_record() {
    [[ -s "$procedure_log" ]] || die "no procedure log for ${version}: no stage has run since the last record"
    # Safe to run again after a failure part-way: the log is appended only once, and the version moves only once.
    local last_logged
    last_logged="$(tail -n 1 "$procedure_log")"
    if ! grep -qxF -- "$last_logged" "$gate_record"; then
        cat "$procedure_log" >>"$gate_record"
    fi
    # The release is out: from here on, builds are of the next version. The build number stays; the next build
    # moves it. `just bump <segment>` changes the version again if the next one is not a revision. Stages run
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

print_colored "$COLOR_BRIGHTYELLOW" "Release ${version}: ${stage}${dry_run_note}"
"stage_${stage}"
