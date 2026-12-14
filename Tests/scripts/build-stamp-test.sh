#!/usr/bin/env bash
#
# Tests for scripts/build-stamp.sh in a throwaway git repository (the real Version.xcconfig and the real
# build counter are never touched). `just test` runs this after the Swift tests. The shared helpers it relies on
# (build-id, ver, build-num) are tested in the homebrew tap.
#
# Usage: Tests/scripts/build-stamp-test.sh [--help]

set -euo pipefail

# Define color codes for terminal output
COLOR_GREEN="\e[32m"         # Used for success messages and instructions
COLOR_RED="\e[31m"           # Used for error messages and warnings
COLOR_YELLOW="\e[33m"        # Used for help text, lists, and informational content
COLOR_RESET="\e[0m"          # Used to reset color formatting

# Function to print colored output
print_colored() {
    local color=$1
    local message=$2
    printf "%b%s%b\n" "$color" "$message" "$COLOR_RESET"
}

if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    print_colored "$COLOR_YELLOW" "Usage: Tests/scripts/build-stamp-test.sh [--help]"
    exit 0
fi

repository_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
scratch="$(mktemp -d "${TMPDIR:-/tmp}/build-stamp-test.XXXXXX")"
trap 'rm -rf "$scratch"' EXIT
failures=0

expect_equal() {
    local description=$1 expected=$2 actual=$3
    if [[ "$expected" == "$actual" ]]; then
        print_colored "$COLOR_GREEN" "  ok    ${description}"
    else
        print_colored "$COLOR_RED" "  FAIL  ${description}: expected [${expected}], got [${actual}]"
        failures=$((failures + 1))
    fi
}

# git in the scratch repository only, with no signing and a neutral identity.
scratch_git() { git -C "$scratch" -c user.name=test -c user.email=test@example.invalid -c commit.gpgsign=false -c tag.gpgsign=false "$@"; }
last_stamp=""
stamp_value() { sed -n "s/^$1=//p" "$last_stamp"; }

mkdir -p "${scratch}/scripts"
for script_name in build-stamp.sh build-id ver build-num; do
    cp "${repository_root}/scripts/${script_name}" "${scratch}/scripts/"
done
printf 'MARKETING_VERSION = 0.5.1\nCURRENT_PROJECT_VERSION = 68\n' >"${scratch}/Version.xcconfig"
printf 'build.noindex/\n' >"${scratch}/.gitignore"
git -C "$scratch" init -q
scratch_git add -A
scratch_git commit -q -m "start"

# The script prints linker flags; the last one is the path of the stamp file it wrote.
stamp() {
    local output
    output="$("${scratch}/scripts/build-stamp.sh" "$@" 2>/dev/null)" || return $?
    last_stamp="${output##*$'\n'}"
}

print_colored "$COLOR_YELLOW" "build-stamp.sh"
stamp --bump
expect_equal "the first counted build adds one to the committed number" "69" "$(stamp_value build)"
expect_equal "an interim build is not a release" "interim" "$(stamp_value kind)"
expect_equal "a clean tree is not dirty" "0" "$(stamp_value dirty)"
stamp --bump
expect_equal "the next counted build adds one more" "70" "$(stamp_value build)"
stamp
expect_equal "a build without --bump keeps the reading" "70" "$(stamp_value build)"
expect_equal "building never edits Version.xcconfig" "68" "$("${scratch}/scripts/build-num")"

printf 'x\n' >"${scratch}/tracked.txt"
scratch_git add tracked.txt
scratch_git commit -q -m "add a file"
printf 'y\n' >"${scratch}/tracked.txt"
stamp --bump
expect_equal "a change to a tracked file is dirty" "1" "$(stamp_value dirty)"
expect_equal "the commit has no + in the stamp" "$(scratch_git rev-parse --short=7 HEAD)" "$(stamp_value commit)"

status=0; stamp --release || status=$?
expect_equal "a release build refuses a dirty tree" "1" "$status"
scratch_git checkout -- tracked.txt
printf 'z\n' >"${scratch}/untracked.txt"
status=0; stamp --release || status=$?
expect_equal "a release build refuses an untracked file" "1" "$status"
rm "${scratch}/untracked.txt"
stamp --release
expect_equal "a release build carries the release build number" "68" "$(stamp_value build)"
expect_equal "a release build says so" "release" "$(stamp_value kind)"
status=0; stamp --release --bump || status=$?
expect_equal "--release and --bump do not go together" "2" "$status"

# A published dev build (docs/RELEASING.md, "Dev track"): the number comes from its dev-<version>-<n> tag.
reading_before="$("${scratch}/scripts/build-id" --number)"
stamp --dev-build 112
expect_equal "a dev build carries the number it is given" "112" "$(stamp_value build)"
expect_equal "a dev build says so" "dev" "$(stamp_value kind)"
expect_equal "a dev build carries its commit" "$(scratch_git rev-parse --short=7 HEAD)" "$(stamp_value commit)"
expect_equal "a dev build is never counted" "$reading_before" "$("${scratch}/scripts/build-id" --number)"
status=0; stamp --dev-build 112 --bump || status=$?
expect_equal "--dev-build and --bump do not go together" "2" "$status"
status=0; stamp --dev-build 112 --release || status=$?
expect_equal "--dev-build and --release do not go together" "2" "$status"
status=0; stamp --dev-build || status=$?
expect_equal "--dev-build needs a number" "2" "$status"
status=0; stamp --dev-build abc || status=$?
expect_equal "--dev-build refuses a number that is not whole" "2" "$status"
printf 'w\n' >"${scratch}/tracked.txt"
status=0; stamp --dev-build 112 || status=$?
expect_equal "a dev build refuses a dirty tree" "1" "$status"
scratch_git checkout -- tracked.txt

if ((failures > 0)); then
    print_colored "$COLOR_RED" "${failures} check(s) failed"
    exit 1
fi
print_colored "$COLOR_GREEN" "build-stamp checks passed"
