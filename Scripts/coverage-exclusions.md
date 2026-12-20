# Coverage Exclusions

Functions listed here are left out of the totals reported by
`Scripts/coverage.sh`. The format:

- Each `##` section header names a source file, matched as a path suffix, or
  `*` for a pattern that applies everywhere.
- Each pattern below it is a regular expression matched against a function's
  **demangled** name. It is matched against the whole name, so a bare pattern matches
  anywhere in it, including inside a type signature. End a pattern with `$` to
  match only functions the named member owns. A function's demangled name
  starts with its module, so a method of `Selector` demangles as
  `AffectedTestsCore.Selector.…`.
- **Every pattern needs a reason**, on `#` lines directly above it. The report
  prints the reason next to the exclusion, and a pattern without one is an
  error: an exclusion without a reason is not accepted.
- A pattern that matches nothing is also an error: the code it referred to has
  been renamed or deleted, and the exclusion now excludes nothing.
- Don't name a closure by its number (`closure #2`): adding a closure or an
  interpolated log value above it renumbers them, and the rule then excludes
  something else or nothing. Match `closure #\d+` with the function that owns it.
- **A source file that no test reaches** is in none of llvm-cov's records, so
  no pattern can match a function in it. List it as a section with the single
  pattern `.*` and a reason, and the report names it as not measured. A source
  file under `Sources/` or `Plugins/` that is neither measured nor listed here
  fails the run, so that the total always speaks for the whole project.

An exclusion is proposed with its reason and accepted by the Maintainer one at a time.
Code that is untested gets a test, not an exclusion.

Everything above the first section is documentation and is not read as a
rule.

## Sources/affected-tests/main.swift
# The executable's top-level code: three lines that pass the arguments to
# Command.run in AffectedTestsCLI and exit with its status. No test target can
# link an executable's top-level code; everything it calls is measured.
.*

## Plugins/AffectedTestsPlugin/plugin.swift
# SwiftPM compiles a command plugin on its own and never links it into a test,
# so llvm-cov cannot measure it. It only maps SwiftPM's package description to
# the tool's model and runs the tool.
.*
