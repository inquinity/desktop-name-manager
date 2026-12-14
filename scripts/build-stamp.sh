#!/usr/bin/env bash
#
# Write the build stamp (which commit a build came from) and print the linker flags that put it into the
# binary. Used by the justfile and the live-kit script, so `dnm --version` says exactly what you are testing.
#
# Usage: scripts/build-stamp.sh [--bump] [--release] [--dev-build N] [--help]
#   (no option)  a development build: reported as "<version> build <n> · <commit>[+]", + for uncommitted
#                changes to tracked files
#   --bump       first count this build (`just build`, `just build-release` and the live kit do, so every build has
#                its own number; `just test` and the dead-code scan do not). Version.xcconfig is never edited by a build.
#   --release    a release build: reported as "<version> build <build>". Only the release procedure (spec 005) uses
#                this; it never bumps (the release commit already holds the release's build number).
#   --dev-build N  a published dev build (docs/RELEASING.md, "Dev track"): reported like a development build,
#                "<version> build N · <commit>", where N is the number in its dev-<version>-N tag. Like a release it
#                needs a clean tree and never bumps (`just release --dev` already counted it).
# The version comes from Version.xcconfig; the build number is scripts/build-id's odometer.
#
# Prints the linker flags on standard output, one per line (so a path with spaces stays one argument);
# everything else goes to standard error. Read them into an array, for example:
#   stamp_flags=(); while IFS= read -r flag; do stamp_flags+=("$flag"); done < <(scripts/build-stamp.sh)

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

# Function to print colored output (to standard error, so standard output stays the flags)
print_colored() {
    local color=$1
    local message=$2
    printf "%b%s%b\n" "$color" "$message" "$COLOR_RESET" >&2
}

repository_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
stamp_directory="${repository_root}/build.noindex/stamps"
kind="interim"
bump=false
dev_build=""

usage() {
    print_colored "$COLOR_YELLOW" "Usage: scripts/build-stamp.sh [--bump] [--release] [--dev-build N] [--help]"
    print_colored "$COLOR_YELLOW" "Writes build.noindex/stamps/<name>.txt and prints the linker flags that embed it."
}

kinds_given=0
while (($# > 0)); do
    case "$1" in
        --release) kind="release"; kinds_given=$((kinds_given + 1)); shift ;;
        --bump) bump=true; shift ;;
        --dev-build)
            [[ $# -ge 2 && "$2" =~ ^[0-9]+$ ]] || { print_colored "$COLOR_RED" "--dev-build needs a build number"; usage; exit 2; }
            kind="dev"; dev_build="$2"; kinds_given=$((kinds_given + 1)); shift 2 ;;
        -h|--help) usage; exit 0 ;;
        *) print_colored "$COLOR_RED" "Unknown option: $1"; usage; exit 2 ;;
    esac
done

if ((kinds_given > 1)); then
    print_colored "$COLOR_RED" "--release and --dev-build do not go together."
    exit 2
fi
if [[ "$kind" != "interim" && "$bump" == true ]]; then
    print_colored "$COLOR_RED" "A release or published dev build never bumps the build number: --bump does not go with --release or --dev-build."
    exit 2
fi

# The commit, with + when tracked files have uncommitted changes (the same rule the other builds use).
commit_id="$("${repository_root}/scripts/build-id" --commit)"
commit="${commit_id%+}"
dirty=0
[[ "$commit_id" == *+ ]] && dirty=1
# A release or published dev build must match its commit exactly, and nothing untracked may sit in the tree either.
if [[ "$kind" != "interim" && -n "$(git -C "$repository_root" status --porcelain)" ]]; then
    print_colored "$COLOR_RED" "A ${kind} build must come from a clean tree."
    exit 1
fi

# The version comes from Version.xcconfig, the single source. The build number is the odometer (scripts/build-id): a
# release build carries the number its release commit holds (70); any other build carries the odometer reading, and a
# bump counts this build first, so no two builds of a clone share a number.
version="$("${repository_root}/scripts/ver")"
if [[ "$kind" == "release" ]]; then
    build="$("${repository_root}/scripts/build-id" --release --number)"
elif [[ "$kind" == "dev" ]]; then
    build="$dev_build"
elif "$bump"; then
    build="$("${repository_root}/scripts/build-id" --bump --number)"
else
    build="$("${repository_root}/scripts/build-id" --number)"
fi

# The file name carries the stamp, so a different commit changes the link command and forces a relink.
mkdir -p "$stamp_directory"
stamp_file="${stamp_directory}/stamp-${version}-${build}-${commit}-${kind}-${dirty}.txt"
printf 'version=%s\nbuild=%s\ncommit=%s\ndirty=%s\nkind=%s\n' "$version" "$build" "$commit" "$dirty" "$kind" >"$stamp_file"

# -sectcreate takes a segment, a section and a file: the binary then holds the stamp in __DNM,build.
printf '%s\n' -Xlinker -sectcreate -Xlinker __DNM -Xlinker build -Xlinker "$stamp_file"
