# Changelog

What each release of affected-tests changes, newest first. A release is a tag
on main, such as `0.1.0`, and its rows are in `TODOs-Archive.md`. AGENTS.md,
*Releases and versions*, says what a version covers and how a release is made.

## 0.1.0

The first release: the `affected-tests` command, its SwiftPM command plugin,
and the libraries `AffectedTestsCore`, `AffectedTestsSyntax` and
`AffectedTestsCLI`, in Swift 6.2. Prebuilt binaries for macOS (arm64 and
x86_64) and Linux (x86_64 and aarch64, linked statically) are attached to the
release on GitHub.

- Selects the tests a change affects, from the modules the changed files
  belong to and the test files that import them, and prints arguments for
  `swift test`, a filter regex, JSON, or an explanation.
- Reads each test file with `SyntaxScanner`, built on SwiftSyntax and
  SwiftParser, or with `--scanner token` with `TokenScanner`, which needs no
  parser; the package trait `SyntaxScanner`, on by default, builds the first
  (rows 23, 25, 26 and 27).
- Takes the changed files from git, or from a list with `--changed-files`,
  whose relative paths are read from the repository's top level, and warns
  when none lies inside the package (rows 4, 5, 9, 22 and 29).
- Through the plugin, reports errors on standard error and lets a caller tell
  "no tests affected" from "all tests" (rows 7, 8, 19 and 20).
- Prints its version with `--version` (row 28).
