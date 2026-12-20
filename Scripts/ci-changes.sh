#!/usr/bin/env bash
# Says whether a change needs the build and the tests: prints `code=true`
# when any file changed between BASE and HEAD is outside the documentation,
# and `code=false` when every changed file is documentation. A workflow
# appends that line to "$GITHUB_OUTPUT". The changed files go to standard
# error, for the log. Item 21 of TODOs-Archive.md.
#
#   Scripts/ci-changes.sh BASE >> "$GITHUB_OUTPUT"
#
# Documentation is a Markdown file, LICENSE, or anything under Docs/, except
# what lives under Scripts/ or .github/: Scripts/coverage-exclusions.md is
# read by Scripts/coverage.sh. Docs/check-rows.py counts as documentation
# because the rows check runs on every change anyway.
#
# No changed file at all counts as code, so that a run never skips the tests
# for want of an answer. Exits 2 when git can't compare BASE with HEAD.
set -euo pipefail

BASE="${1:?usage: Scripts/ci-changes.sh BASE}"

# Lists the changed files, or fails the script.
# - In a command substitution, a failing git would only give an empty list.
# - Without core.quotePath, git quotes a name with a non-ASCII character, and
#   the quoted name would count as code.
if ! files="$(git -c core.quotePath=false diff --name-only "$BASE" HEAD)"; then
    echo "ci-changes: cannot compare $BASE with HEAD" >&2
    exit 2
fi

is_documentation() {
    case "$1" in
        Scripts/* | .github/*) return 1 ;;
        *.md | LICENSE | Docs/*) return 0 ;;
        *) return 1 ;;
    esac
}

echo "Changed since $BASE:" >&2
code=false
if [[ -z "$files" ]]; then
    echo "  (nothing)" >&2
    code=true
fi
while IFS= read -r file; do
    [[ -n "$file" ]] || continue
    if is_documentation "$file"; then
        echo "  documentation: $file" >&2
    else
        echo "  code:          $file" >&2
        code=true
    fi
done <<< "$files"
echo "code=$code"
