# Coverage Exclusions

Functions listed here are left out of the totals reported by
`Scripts/coverage.sh`. The format:

- Each `##` section header names a source file, matched as a path suffix, or
  `*` for a pattern that applies everywhere.
- Each pattern below it is a regular expression matched against a function's
  **demangled** name. It is matched against the whole name, so a bare pattern matches
  anywhere in it, including inside a type signature. End a pattern with `$` to
  match only functions the named member owns. The module and its main type are
  both named `Framework`, so a method of the struct demangles as
  `Framework.Framework.…`.
- **Every pattern needs a reason**, on `#` lines directly above it. The report
  prints the reason next to the exclusion, and a pattern without one is an
  error: an exclusion without a reason is not accepted.
- A pattern that matches nothing is also an error: the code it referred to has
  been renamed or deleted, and the exclusion now excludes nothing.
- Don't name a closure by its number (`closure #2`): adding a closure or an
  interpolated log value above it renumbers them, and the rule then excludes
  something else or nothing. Match `closure #\d+` with the function that owns it.

An exclusion is proposed with its reason and accepted by the Maintainer one at a time.
Code that is untested gets a test, not an exclusion.

There are no exclusions yet. Add the first one as a `##` section below this
paragraph; everything above the first section is documentation and is not
read as a rule.
