#!/usr/bin/env bash
#
# Coverage for a framework on macOS and the iOS Simulator, with the
# exclusions in coverage-exclusions.md applied and their reasons printed.
#
#   Scripts/coverage.sh [--platform all|macos|ios] [--simulator UDID]
#                       [--min PERCENT] [--verbose] [--exclusions-only]
#                       [--results FOLDER] [--lcov]
#                                           (the floor is 80% by default)
#
# Brought over from another project, without the steps only its app needs. Each
# platform's profile is read against that platform's build of the framework:
# every test links it, so one run leaves one profile that covers all of it.

set -uo pipefail
cd "$(dirname "$0")/.."

REPORT="Scripts/coverage-report.py"
EXCLUSIONS="Scripts/coverage-exclusions.md"
# The Maintainer's floor is 80%, per platform (item 4). Override with --min;
# --verbose lists every excluded function, --exclusions-only skips the table.
MIN_ARG="--min 80"
EXTRA=""
PLATFORM="all"
SIMULATOR=""
RESULTS_KEPT=""
LCOV=""

usage() {
    cat <<'USAGE'
Coverage for a framework: every test, one figure per file, per
platform.

    Scripts/coverage.sh [options]

Runs every test with coverage instrumentation on macOS and on the iOS
Simulator, and prints a table per platform from that run's profile, with the
exclusions in Scripts/coverage-exclusions.md applied and their reasons shown.
Each platform must reach the floor on its own; only line coverage is checked,
regions and functions are reported alongside.

The iOS Simulator is the newest available iPhone whose iOS is at least the
package's deployment target (the same rule as Scripts/build-all.sh), unless
--simulator names one. With iOS measured and no such simulator, the run fails.

Builds into .build/coverage/macos and .build/coverage/ios, a DerivedData of
its own per platform, so a test run in Xcode cannot replace this run's profile; the first
run of each builds from scratch. Result bundles are removed afterward, unless
--results names a folder to keep them in. The xcodebuild logs are left in each
platform's folder, as xcodebuild.log, replaced on every run.

Options:
    --platform NAME     all (default), macos or ios
    --simulator UDID    measure iOS on this simulator
    --min PERCENT       fail below this line coverage on any platform (default 80)
    --verbose           list every excluded function, names shortened
    --exclusions-only   print the exclusions and skip the tables
    --results FOLDER    keep each run's result bundle there, as macos.xcresult and
                        ios.xcresult (Scripts/build-all.sh compares them)
    --lcov              write LCOV to standard output, for a coverage service, and
                        everything else to standard error; see LCOV below
    -h, --help          this text

Exit status:
    0   every platform measured met the threshold
    1   line coverage below --min on a platform, no lines measured, the build
        or a test failed, or no simulator fits
    2   the exclusions file is unusable: a pattern with no reason, a pattern
        matching nothing on a platform, or a demangler failure; or an unknown
        option

LCOV:
    With --lcov, standard output holds nothing but LCOV, and the tables and
    every message go to standard error. Each platform's coverage is written
    after its table. Each platform's records start with a TN: line naming
    it, macos or ios, and the SF: paths are relative to the repository, as
    Framework/SlidingWindow.swift. With both platforms measured, each file
    has two records, one per platform, and the script doesn't merge them.
    The LCOV is llvm-cov's own: the exclusions are not applied to it, and
    its LF and LH count more lines than the tables do. The floor and the
    exit status are the same as without --lcov: the LCOV is written for a
    platform below the floor too, and the run then exits 1.

Examples:
    Scripts/coverage.sh                     # both platforms, the usual run
    Scripts/coverage.sh --platform macos    # the quicker run, macOS only
    Scripts/coverage.sh --verbose           # with every excluded function
    Scripts/coverage.sh --min 90            # a stricter floor
    Scripts/coverage.sh --exclusions-only   # review the exclusions alone
    Scripts/coverage.sh --lcov > coverage.info   # LCOV for a coverage service
USAGE
}

while [ $# -gt 0 ]; do
    case "$1" in
        --platform)
            PLATFORM="${2:?--platform needs all, macos or ios}"; shift 2
            case "$PLATFORM" in
                all|macos|ios) ;;
                *) echo "unknown platform: $PLATFORM" >&2; echo >&2; usage >&2; exit 2 ;;
            esac ;;
        --simulator) SIMULATOR="${2:?--simulator needs a UDID}"; shift 2 ;;
        --results) RESULTS_KEPT="${2:?--results needs a folder}"; shift 2 ;;
        --min) MIN_ARG="--min ${2:?--min needs a percentage}"; shift 2 ;;
        --verbose|--exclusions-only) EXTRA="$EXTRA $1"; shift ;;
        --lcov) LCOV=1; shift ;;
        -h|--help) usage; exit 0 ;;
        *) echo "unknown option: $1" >&2; echo >&2; usage >&2; exit 2 ;;
    esac
done

# With --lcov, standard output is kept as descriptor 3 for the LCOV, and
# everything else the script and its commands print goes to standard error, so
# no message reaches the LCOV (item 136).
if [ -n "$LCOV" ]; then
    exec 3>&1 1>&2
fi

case "$PLATFORM" in
    all) PLATFORMS="macos ios" ;;
    *) PLATFORMS="$PLATFORM" ;;
esac

export SWIFT_DEMANGLE="$(xcrun --find swift-demangle)"

# The simulator is resolved before anything is built, so a missing one fails at
# once rather than after the macOS run.
if [ "$PLATFORM" != "macos" ]; then
    . Scripts/ios-simulator.sh
    resolve_ios_simulator "$SIMULATOR" || exit 1
fi

# A DerivedData of its own per platform, inside the repository and ignored by
# git. Every test run in a shared DerivedData writes its profile to the same
# ProfileData folder, so a run in Xcode overlapping this one could replace the
# profile the report reads. ProfileData also holds one folder per device (the
# Mac's id, or a simulator's UDID), so with two platforms in one DerivedData
# the script couldn't tell which profile is which platform's. Kept between
# runs, so only the first run of each builds from scratch; nothing removes them but
# `rm -rf .build/coverage`.
#
# Each test run replaces ProfileData whole (measured: a second run left none of
# the first run's raw profiles behind), so the merged profile is always this
# run's. Result bundles are not replaced but accumulate under Logs/Test, so each
# run writes its bundle to a temporary folder, removed afterward.
# --results keeps the bundles for a caller: build-all.sh compares the tests
# they record with the package's.
if [ -n "$RESULTS_KEPT" ]; then
    RESULTS="$RESULTS_KEPT"
    mkdir -p "$RESULTS"
else
    RESULTS="$(mktemp -d -t framework-coverage)"
    trap 'rm -rf "$RESULTS"' EXIT
fi

STATUS=0

for platform in $PLATFORMS; do
    DERIVED="$PWD/.build/coverage/$platform"
    LOG="$DERIVED/xcodebuild.log"
    mkdir -p "$DERIVED"
    case "$platform" in
        macos)
            DESTINATION="platform=macOS"
            BINARY="$DERIVED/Build/Products/Debug/Framework.framework/Framework"
            LABEL="macOS"
            ;;
        ios)
            DESTINATION="$IOS_SIMULATOR"
            BINARY="$DERIVED/Build/Products/Debug-iphonesimulator/Framework.framework/Framework"
            LABEL="iOS Simulator, $SIMULATOR_NAME"
            ;;
    esac

    echo "Running every test with coverage instrumentation on ${LABEL}…"
    rm -rf "$RESULTS/$platform.xcresult"
    xcodebuild test -project Framework.xcodeproj -scheme Framework -destination "$DESTINATION" \
        -derivedDataPath "$DERIVED" -enableCodeCoverage YES \
        -resultBundlePath "$RESULTS/$platform.xcresult" > "$LOG" 2>&1 || {
        echo "build or tests failed: see $LOG" >&2; exit 1
    }

    PROFILES=("$DERIVED"/Build/ProfileData/*/Coverage.profdata)
    if [ ! -e "${PROFILES[0]}" ] || [ "${#PROFILES[@]}" -ne 1 ]; then
        echo "error: expected one coverage profile in $DERIVED/Build/ProfileData, found ${#PROFILES[@]}" >&2
        exit 1
    fi
    if [ ! -e "$BINARY" ]; then
        echo "error: missing coverage input: $BINARY" >&2
        exit 1
    fi

    echo
    xcrun llvm-cov export "$BINARY" -instr-profile "${PROFILES[0]}" \
        -ignore-filename-regex='FrameworkTests/' \
        | python3 "$REPORT" "$EXCLUSIONS" --label "Example framework, $LABEL" --root "$PWD" \
            --ignore '/FrameworkTests/' $MIN_ARG $EXTRA
    result=$?
    echo
    # llvm-cov writes absolute SF: paths, and its -path-equivalence doesn't
    # change them (measured in item 136), so the repository's root is cut off
    # here. index() compares the path as text, where sed would read it as a
    # pattern.
    if [ -n "$LCOV" ]; then
        {
            echo "TN:$platform"
            xcrun llvm-cov export -format=lcov "$BINARY" -instr-profile "${PROFILES[0]}" \
                -ignore-filename-regex='FrameworkTests/' \
                | awk -v root="SF:$PWD/" 'index($0, root) == 1 { $0 = "SF:" substr($0, length(root) + 1) } { print }'
        } >&3 || {
            echo "error: llvm-cov could not write LCOV for $platform" >&2; exit 1
        }
    fi
    # An unusable exclusions file outranks a platform below the floor.
    if [ "$result" -eq 2 ] || { [ "$result" -ne 0 ] && [ "$STATUS" -eq 0 ]; }; then
        STATUS=$result
    fi
done

exit "$STATUS"
