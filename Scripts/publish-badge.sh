#!/usr/bin/env bash
# Commits the badge JSON held in $BADGE to FILE on the `badges` branch and
# pushes it, creating the branch the first time; does nothing when FILE already
# holds that JSON. The Linux workflow runs it after a push to main, with a
# token that may write.
#
#   BADGE='{"schemaVersion": 1, …}' Scripts/publish-badge.sh coverage-linux.json
#
# It pushes to GitHub's copy of $GITHUB_REPOSITORY with $GH_TOKEN, or to
# REMOTE when that is set, for testing.
set -euo pipefail

FILE="${1:?usage: Scripts/publish-badge.sh FILE (with the badge JSON in BADGE)}"
: "${BADGE:?BADGE must hold the badge JSON}"
REMOTE="${REMOTE:-https://x-access-token:${GH_TOKEN:?GH_TOKEN must hold a token}@github.com/${GITHUB_REPOSITORY:?}.git}"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cd "$work"
git init -q
git remote add origin "$REMOTE"
if git fetch -q --depth 1 origin badges 2>/dev/null; then
    git checkout -q -b badges FETCH_HEAD
else
    # First publication: the branch starts with no history of its own.
    git symbolic-ref HEAD refs/heads/badges
fi

printf '%s\n' "$BADGE" > "$FILE"
git add "$FILE"
if git diff --cached --quiet; then
    echo "$FILE already holds this badge"
    exit 0
fi
git -c user.name="github-actions[bot]" \
    -c user.email="41898282+github-actions[bot]@users.noreply.github.com" \
    commit -q -m "Coverage badge for ${GITHUB_SHA:-a local run}"
git push -q origin HEAD:badges
echo "published $FILE: $BADGE"
