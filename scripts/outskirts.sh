#!/usr/bin/env bash
#
# Scan the package for unused code with outskirts and fail on any finding.
# Read-only: it builds into build.noindex/ and prints a report; it changes no tracked file.
#
# Usage: scripts/outskirts.sh [--help]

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

usage() {
    print_colored "$COLOR_YELLOW" "Usage: scripts/outskirts.sh [--help]"
    print_colored "$COLOR_YELLOW" "Scans the Swift package for unused code and exits non-zero on any finding."
    print_colored "$COLOR_YELLOW" "Configuration: .outskirts.yml. Requires the 'outskirts' command (brew install tiny-earth-moon/tap/outskirts)."
}

while (($# > 0)); do
    case "$1" in
        -h|--help) usage; exit 0 ;;
        *) print_colored "$COLOR_RED" "Unknown option: $1"; usage; exit 2 ;;
    esac
done

if ! command -v outskirts >/dev/null 2>&1; then
    print_colored "$COLOR_RED" "outskirts is not installed. Install it with: brew install tiny-earth-moon/tap/outskirts"
    exit 1
fi

# Run from the repository root so Package.swift and .outskirts.yml are found.
repository_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repository_root"

print_colored "$COLOR_BRIGHTYELLOW" "Scanning for unused code (outskirts $(outskirts --version))..."
# outskirts reads the compiler's index store. With Xcode 27's default SwiftPM build system
# that store is not written where outskirts looks, so the native build system is used.
# The native build system keeps its index store under the architecture folder of the scratch path.
index_store="${repository_root}/build.noindex/$(uname -m)-apple-macosx/debug/index/store"
scan_status=0
dot_build_existed=false
[[ -d "${repository_root}/.build" ]] && dot_build_existed=true
# A reviewed baseline (docs/dead-code-baseline.txt, written by outskirts itself) is used when there is one.
baseline_flags=()
[[ -f "${repository_root}/docs/dead-code-baseline.txt" ]] && baseline_flags=(--baseline "${repository_root}/docs/dead-code-baseline.txt")
outskirts scan --strict --disable-update-check --index-store-path "$index_store" ${baseline_flags[@]+"${baseline_flags[@]}"} \
    -- --build-system native --scratch-path "${repository_root}/build.noindex" || scan_status=$?

# outskirts asks SwiftPM about the package first, which can create a .build folder; we do not use it, so
# remove it unless it was there before this run.
if ! "$dot_build_existed" && [[ -d "${repository_root}/.build" ]]; then
    rm -rf "${repository_root}/.build"
fi

if ((scan_status == 0)); then
    print_colored "$COLOR_GREEN" "No unused code found."
else
    print_colored "$COLOR_RED" "outskirts failed or reported unused code (see above)."
    exit 1
fi
