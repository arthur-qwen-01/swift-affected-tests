# TODO

**Temporary.** This list stands in until the WORKFLOW rules are uploaded; then
its items move to where those rules say, and this file is deleted.

Each item ends with a suggested fix. None is applied yet.

## Waiting on the Maintainer

- [ ] **WORKFLOW rules.** The expected way of working, to be adapted to this
  repository. This file goes when they land.
- [ ] **Structured Concurrency guidelines.** To be applied to the code and
  added to `CONVENTIONS.md`.
  - *Suggested fix:* mark the value types `Sendable` (`PackageModel`,
    `Target`, `SourceFacts`, `Selection`, `TestTargetSelection`,
    `SelectorOptions`, `ShellError`, `Shell.Output`); they are immutable since
    the review of #1, so this costs nothing. `Selector.readFile` then needs to
    be a `@Sendable` closure.
- [ ] **Coverage rules.** To follow the rule "Every public initializer, method
  and computed property has a test that calls it" in `CONVENTIONS.md`.
  - *Suggested fix:* run `swift test --enable-code-coverage` in CI and fail
    below a threshold that the rules set.

## Bugs

- [ ] **A wrong `--changed-files` path runs no tests, silently.**
  `changedFiles(_:packagePath:model:)` in `main.swift` reads an unreadable file
  as empty, so the tool prints `--skip .*`. A typo in CI skips every test.
  - *Suggested fix:* replace `FileManager.default.contents(atPath:) ?? Data()`
    with a `guard let`, and `fail("cannot read \(path)")` (exit code 1) when
    it gives `nil`. An empty file stays valid: it means nothing changed. Add a
    test for both.
- [ ] **Unusual file names from git are not matched.** `Git.changedFiles`
  reads `git diff --name-only` and `git ls-files`, which quote and escape paths
  with non-ASCII characters or spaces, so those files map to no target.
  - *Suggested fix:* add `-z` to the three git commands and split their output
    on `"\0"` instead of `"\n"` in `Git.lines`. Add a file named `café.swift`
    and one with a space to the git test in `ShellTests.swift`.
- [ ] **`Shell.execute` can deadlock.** It reads standard output to the end
  before reading standard error; a program that fills the standard-error pipe
  first blocks forever.
  - *Suggested fix:* read standard error on another thread (or with an
    `async let` once the concurrency guidelines are in) while standard output
    is read, then wait for both before `waitUntilExit()`. A test runs a shell
    command that writes 1 MB to standard error and checks it returns.

## To check

- [ ] **macOS.** The plugin's sandbox may block `git` (the README suggests
  `--disable-sandbox`); untested.
  - *Suggested fix:* run the plugin on a Mac with and without
    `--disable-sandbox`. If git is blocked, ask for permission in the
    plugin's manifest entry, or document the flag as required.
- [ ] **Exit code 3 through the plugin.** `--format regex` exits with 3 when
  nothing is affected, but the plugin throws on it, and SwiftPM probably exits
  with a generic failure code instead, so a script can't tell "nothing to run"
  from an error.
  - *Suggested fix:* check what `swift package affected-tests` exits with. If
    the 3 is lost, have the plugin call `exit(3)` itself instead of throwing,
    or print an empty result and document that the plugin exits 0.
- [ ] **`--changed-files` paths are resolved against the package root.** CI
  providers usually give them relative to the repository root, which differs
  when the package is in a subdirectory.
  - *Suggested fix:* resolve relative paths against
    `git rev-parse --show-toplevel` when the package is in a git repository,
    and against the package root otherwise; or add a `--paths-relative-to`
    option. Document whichever is chosen.

## Housekeeping

- [ ] **No CI.** Add a workflow that builds and runs `swift test`.
  - *Suggested fix:* a GitHub Actions workflow with a Linux job in the
    `swift:6.2` container (as used for #1) and a macOS job, both running
    `swift build` and `swift test`.
- [ ] **No license file.**
  - *Suggested fix:* the Maintainer picks a license; add it as `LICENSE`.
- [ ] **Swift version.** `Package.swift` says `swift-tools-version:5.9`, but the
  tests use Swift Testing, which needs Swift 6.
  - *Suggested fix:* raise it to `swift-tools-version:6.0`. That turns on the
    Swift 6 language mode, so it goes with the concurrency work.
- [ ] **Deprecated plugin APIs.** The plugin uses `Path` and `.string`, which
  newer SwiftPM deprecates in favour of `URL`.
  - *Suggested fix:* use `pluginWorkDirectoryURL`, `directoryURL` and
    `tool.url` after raising the tools version.
- [ ] **Behaviour change in #1.** `--format` is now checked where it is parsed:
  `--format nope --help` fails instead of printing help.
  - *Suggested fix:* keep it, since a bad option is an error either way; or
    check for `--help` before anything else in `parse` if help must always
    win.
