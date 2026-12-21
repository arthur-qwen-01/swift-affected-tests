#!/usr/bin/env bash
# Checks that SwiftPM takes an artifact bundle as a binaryTarget and that a
# command plugin runs the binary in it on this host, printing VERSION. The
# release workflow runs it on macOS and on Linux, x86_64 and aarch64: with the
# bundle's file before publishing, and with its URL and checksum after. Row 30.
#
#   Scripts/check-artifact-bundle.sh 0.1.0 dist/affected-tests-0.1.0.artifactbundle.zip
#   Scripts/check-artifact-bundle.sh 0.1.0 https://…/affected-tests-0.1.0.artifactbundle.zip CHECKSUM
#
# It builds a package of its own in a temporary directory, whose binary target
# is named apart from the artifact, as it is beside the tool's own target.
set -euo pipefail

usage='usage: Scripts/check-artifact-bundle.sh VERSION (ZIP | URL CHECKSUM)'
VERSION="${1:?$usage}"
SOURCE="${2:?$usage}"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
if [[ "$SOURCE" == https://* ]]; then
    target=".binaryTarget(name: \"AffectedTestsBinary\", url: \"$SOURCE\", checksum: \"${3:?$usage}\")"
else
    cp "$SOURCE" "$work/bundle.zip"
    target='.binaryTarget(name: "AffectedTestsBinary", path: "bundle.zip")'
fi

mkdir -p "$work/Plugins/Check"
cat > "$work/Package.swift" <<MANIFEST
// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "BundleCheck",
    targets: [
        $target,
        .plugin(
            name: "Check",
            capability: .command(intent: .custom(verb: "check-bundle", description: "Runs the bundle's binary.")),
            dependencies: ["AffectedTestsBinary"]
        ),
    ]
)
MANIFEST
cat > "$work/Plugins/Check/Check.swift" <<'PLUGIN'
import Foundation
import PackagePlugin

@main
struct Check: CommandPlugin {
    func performCommand(context: PluginContext, arguments: [String]) async throws {
        let tool = try context.tool(named: "affected-tests")
        let output = Pipe()
        let process = Process()
        process.executableURL = tool.url
        process.arguments = ["--version"]
        process.standardOutput = output
        try process.run()
        let version = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        print("version: \(version.trimmingCharacters(in: .whitespacesAndNewlines))")
    }
}
PLUGIN

status=0
result="$(cd "$work" && swift package check-bundle 2>&1)" || status=$?
echo "$result"
if ((status != 0)); then
    echo "error: SwiftPM couldn't run the bundle's binary (exit status $status)" >&2
    exit "$status"
fi
if ! grep -qx "version: $VERSION" <<< "$result"; then
    echo "error: the bundle's binary doesn't print $VERSION on this host" >&2
    exit 1
fi
echo "the bundle runs on this host and prints $VERSION"
