#!/usr/bin/env bash
# Says whether a change needs the build and the tests: prints `code=true`
# when any file changed between BASE and HEAD is outside the documentation,
# and `code=false` when every changed file is documentation. A workflow
# appends that line to "$GITHUB_OUTPUT". The changed files go to standard
# error, for the log. Item 21 of TODOs-Archive.md.
#
#   Scripts/ci-changes.sh BASE [LIST] >> "$GITHUB_OUTPUT"
#
# LIST, Scripts/ci-documentation.md at the repository's root by default, says
# which files are documentation, with a regular expression and a reason for
# each; its own text says how.
#
# No changed file at all counts as code, so that a run never skips the tests
# for want of an answer. Exits 2 when git can't compare BASE with HEAD or
# LIST is unusable.
set -euo pipefail

BASE="${1:?usage: Scripts/ci-changes.sh BASE [LIST]}"
LIST="${2:-$(git rev-parse --show-toplevel)/Scripts/ci-documentation.md}"

fail() {
    echo "ci-changes: $1" >&2
    exit 2
}

# Reads LIST into `documentation` and `exceptions`: the patterns of its
# `## Documentation` and `## Not documentation` sections.
documentation=()
exceptions=()
read_list() {
    local section="" reason=false line
    [[ -r "$LIST" ]] || fail "cannot read $LIST"
    while IFS= read -r line || [[ -n "$line" ]]; do
        case "$line" in
            "## Documentation")
                section=documentation reason=false
                continue
                ;;
            "## Not documentation")
                section=exceptions reason=false
                continue
                ;;
            "## "*) fail "$LIST: unknown section: $line" ;;
        esac
        [[ -n "$section" ]] || continue
        if [[ "$line" == "#"* ]]; then
            reason=true
            continue
        fi
        if [[ -z "${line// /}" ]]; then
            reason=false
            continue
        fi
        $reason || fail "$LIST: a pattern without a reason: $line"
        # bash's =~ returns 2 for a pattern it can't compile.
        local status=0
        [[ "" =~ $line ]] || status=$?
        ((status != 2)) || fail "$LIST: not a regular expression: $line"
        if [[ "$section" == documentation ]]; then
            documentation+=("$line")
        else
            exceptions+=("$line")
        fi
    done < "$LIST"
}

# Whether `path` is documentation: no exception matches it, and a
# documentation pattern does.
is_documentation() {
    local path="$1" pattern
    for pattern in ${exceptions[@]+"${exceptions[@]}"}; do
        [[ "$path" =~ $pattern ]] && return 1
    done
    for pattern in ${documentation[@]+"${documentation[@]}"}; do
        [[ "$path" =~ $pattern ]] && return 0
    done
    return 1
}

read_list

# Lists the changed files, or fails the script.
# - In a command substitution, a failing git would only give an empty list.
# - Without core.quotePath, git quotes a name with a non-ASCII character, and
#   the quoted name would count as code.
if ! files="$(git -c core.quotePath=false diff --name-only "$BASE" HEAD)"; then
    fail "cannot compare $BASE with HEAD"
fi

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
