#!/usr/bin/env bash
# Packs the release's binaries into one SwiftPM artifact bundle (SE-0305), the
# form a package's binaryTarget downloads: the universal macOS binary and the
# static Linux ones for x86_64 and aarch64, each a variant of the executable
# artifact `affected-tests`. The release workflow runs it; row 30.
#
#   Scripts/artifact-bundle.sh 0.1.0 dist
#
# DIR holds the release's archives, affected-tests-VERSION-macos.tar.gz and
# affected-tests-VERSION-linux-{x86_64,aarch64}.tar.gz. It writes
# affected-tests-VERSION.artifactbundle.zip into DIR and prints its checksum,
# which a binaryTarget names and `swift package compute-checksum` computes.
# The zip's entries are sorted and dated alike, so that two packings of the
# same binaries have the same checksum.
set -euo pipefail

VERSION="${1:?usage: Scripts/artifact-bundle.sh VERSION DIR}"
DIR="$(cd "${2:?usage: Scripts/artifact-bundle.sh VERSION DIR}" && pwd)"
ZIP="affected-tests-$VERSION.artifactbundle.zip"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
bundle="$work/affected-tests.artifactbundle"

# Each variant: the archive's suffix, and the triples SwiftPM may run it on.
# The Linux binaries are static, so any Linux host of their architecture runs
# them; SwiftPM names a Linux host by its gnu triple.
variants=(
    'macos|"arm64-apple-macosx", "x86_64-apple-macosx"'
    'linux-x86_64|"x86_64-unknown-linux-gnu"'
    'linux-aarch64|"aarch64-unknown-linux-gnu"'
)
entries=()
for variant in "${variants[@]}"; do
    name="${variant%%|*}"
    triples="${variant#*|}"
    mkdir -p "$bundle/$name"
    tar -xzf "$DIR/affected-tests-$VERSION-$name.tar.gz" -C "$bundle/$name"
    [[ -x "$bundle/$name/affected-tests" ]]
    entries+=("        { \"path\": \"$name/affected-tests\", \"supportedTriples\": [$triples] }")
done
cp "$bundle/macos/LICENSE" "$bundle/LICENSE"

{
    echo '{'
    echo '  "schemaVersion": "1.0",'
    echo '  "artifacts": {'
    echo '    "affected-tests": {'
    echo "      \"version\": \"$VERSION\","
    echo '      "type": "executable",'
    echo '      "variants": ['
    (IFS=$'\n'; echo "${entries[*]}") | sed '$!s/$/,/'
    echo '      ]'
    echo '    }'
    echo '  }'
    echo '}'
} > "$bundle/info.json"

find "$bundle" -exec touch -h -d '2000-01-01T00:00:00Z' {} +
rm -f "$DIR/$ZIP"
(cd "$work" && find affected-tests.artifactbundle | LC_ALL=C sort | zip -q -X "$DIR/$ZIP" -@)
cat "$bundle/info.json"
sha256sum "$DIR/$ZIP" | cut -d ' ' -f 1
