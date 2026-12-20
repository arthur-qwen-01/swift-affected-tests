#!/usr/bin/env bash
# Writes a job summary in Markdown: a heading and the coverage table that
# Scripts/coverage.sh printed, or a note that there is none. CODE is what
# Scripts/ci-changes.sh said: `false` when only documentation changed and
# nothing was built, so there is no table to show.
#
#   Scripts/ci-summary.sh Linux coverage.txt [CODE] >> "$GITHUB_STEP_SUMMARY"
set -euo pipefail

PLATFORM="${1:?usage: Scripts/ci-summary.sh PLATFORM COVERAGE_OUTPUT}"
OUTPUT="${2:?usage: Scripts/ci-summary.sh PLATFORM COVERAGE_OUTPUT}"
CODE="${3:-}"

echo "## Coverage on $PLATFORM"
echo
if [[ "$CODE" == false ]]; then
    echo "Only documentation changed, so nothing was built or tested."
elif [[ -s "$OUTPUT" ]]; then
    echo '```'
    cat "$OUTPUT"
    echo '```'
else
    echo "No coverage output: an earlier step failed. See the job's log."
fi
