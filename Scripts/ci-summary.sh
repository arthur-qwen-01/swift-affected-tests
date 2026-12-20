#!/usr/bin/env bash
# Writes a job summary in Markdown: a heading and the coverage table that
# Scripts/coverage.sh printed, or a note that there is none.
#
#   Scripts/ci-summary.sh Linux coverage.txt >> "$GITHUB_STEP_SUMMARY"
set -euo pipefail

PLATFORM="${1:?usage: Scripts/ci-summary.sh PLATFORM COVERAGE_OUTPUT}"
OUTPUT="${2:?usage: Scripts/ci-summary.sh PLATFORM COVERAGE_OUTPUT}"

echo "## Coverage on $PLATFORM"
echo
if [[ -s "$OUTPUT" ]]; then
    echo '```'
    cat "$OUTPUT"
    echo '```'
else
    echo "No coverage output: an earlier step failed. See the job's log."
fi
