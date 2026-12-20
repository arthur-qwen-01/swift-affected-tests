# TODO

**Temporary.** This list stands in until the WORKFLOW rules are uploaded; then
its items move to where those rules say, and this file is deleted.

## Waiting on the Maintainer

- [ ] **WORKFLOW rules.** The expected way of working, to be adapted to this
  repository. This file goes when they land.
- [ ] **Structured Concurrency guidelines.** To be applied to the code (for
  example `Sendable` on the value types, which are immutable since the review
  of #1) and added to `CONVENTIONS.md`.
- [ ] **Coverage rules.** To follow the rule "Every public initializer, method
  and computed property has a test that calls it" in `CONVENTIONS.md`.

## Bugs

- [ ] **A wrong `--changed-files` path runs no tests, silently.**
  `changedFiles(_:packagePath:model:)` in `main.swift` reads an unreadable file
  as empty, so the tool prints `--skip .*`. A typo in CI skips every test. It
  should fail with an error.
- [ ] **Unusual file names from git are not matched.** `Git.changedFiles`
  reads `git diff --name-only` and `git ls-files`, which quote and escape paths
  with non-ASCII characters or spaces, so those files map to no target. Read
  with `-z` instead.
- [ ] **`Shell.execute` can deadlock.** It reads standard output to the end
  before reading standard error; a program that fills the standard-error pipe
  first blocks forever. Read both pipes at once.

## To check

- [ ] **macOS.** The plugin's sandbox may block `git` (the README suggests
  `--disable-sandbox`); untested.
- [ ] **Exit code 3 through the plugin.** `--format regex` exits with 3 when
  nothing is affected, but the plugin throws on it, and SwiftPM probably exits
  with a generic failure code instead.
- [ ] **`--changed-files` paths are resolved against the package root.** CI
  providers usually give them relative to the repository root, which differs
  when the package is in a subdirectory.

## Housekeeping

- [ ] **No CI.** Add a workflow that builds and runs `swift test`.
- [ ] **No license file.**
- [ ] **Swift version.** `Package.swift` says `swift-tools-version:5.9`, but the
  tests use Swift Testing, which needs Swift 6.
- [ ] **Deprecated plugin APIs.** The plugin uses `Path` and `.string`, which
  newer SwiftPM deprecates in favour of `URL`.
- [ ] **Behaviour change in #1.** `--format` is now checked where it is parsed:
  `--format nope --help` fails instead of printing help. Keep it, or restore
  the old order.
