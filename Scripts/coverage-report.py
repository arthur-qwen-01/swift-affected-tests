#!/usr/bin/env python3
"""Print a coverage table from `llvm-cov export` JSON, applying the
function-level exclusions listed in a coverage-exclusions.md file.

Usage: llvm-cov export … | coverage-report.py <exclusions.md> [options]

  --label NAME   name this run in the table header (e.g. "affected-tests, Linux")
  --root PATH    only report files under this directory
  --ignore REGEX leave out files whose path matches (e.g. the test sources)
  --min PERCENT  exit 1 if total line, region or function coverage is below this
  --source PATH  a source file the report must account for (repeatable): one
                 that no test reaches is an error, unless an exclusion names it
  --module NAME  a module whose name is shortened away in --verbose (repeatable)
  --verbose      list every excluded function
  --uncovered    list each file's uncovered lines and the functions that never ran
  --badge FILE   also write a shields.io endpoint badge to FILE: the line
                 coverage, green if the run passed and red if it failed
  --exclusions-only
                 print the exclusions and skip the table

Exit status: 0 passed; 1 below --min, no lines measured, or a --source that
no test reaches and no exclusion names; 2 the exclusions file is unusable or an
exclusion matched nothing.

Reads the JSON on stdin. Functions whose demangled name matches an exclusion
expression for their file are dropped from the totals, and the reason given
for each exclusion is printed with it.

Region and function figures are recomputed from each surviving function.
Lines are counted the way `llvm-cov show` counts them: a line is covered when
the innermost region active at its start ran, or a region beginning on it did.
Lines whose innermost region belongs to an excluded function are not counted.
Counting a line as covered when *any* region on it ran would be simpler, but
then a branch that never ran inside a function that did reads as covered
lines, and the line figure reads higher than it is.

Four things keep the figures honest: a reason is required for every pattern
and shown in the output; a pattern or section that matches nothing is an
error, not ignored; a demangler failure is an error rather than a silent
fallback that disables every exclusion; and a threshold can fail the run.

A source file that no test reaches is in none of llvm-cov's function records,
so it would be missing from the table without a word. Each --source is
therefore accounted for: measured, or named by an exclusion section, whose
reason is printed with it as not measured, or else the run fails.
"""

import argparse
import json
import os
import re
import subprocess
import sys


class ExclusionError(Exception):
    """The exclusions file cannot be trusted, so the report must not run."""


class Exclusion:
    def __init__(self, section, pattern, reason, line_number):
        self.section = section
        self.pattern = re.compile(pattern)
        self.source = pattern
        self.reason = reason
        self.line_number = line_number
        self.hits = 0


def parse_exclusions(path):
    """Return the exclusions declared in `path`.

    Every pattern must be preceded by a `#` line giving the reason it is
    excluded. A pattern without one is an error: an exclusion without a
    reason is not accepted.
    """
    if not path or not os.path.exists(path):
        return []

    exclusions, section, reason = [], None, None
    with open(path) as handle:
        for number, raw in enumerate(handle, start=1):
            # Indented lines are prose or an example block, and everything
            # before the first section is the file's own documentation.
            if raw[:1].isspace():
                continue
            line = raw.strip()
            if line.startswith("## "):
                section, reason = line[3:].strip(), None
            elif line.startswith("#"):
                text = line.lstrip("#").strip()
                reason = f"{reason} {text}" if reason else text
            elif not line or section is None:
                continue
            elif not reason:
                raise ExclusionError(
                    f"{path}:{number}: '{line}' has no reason: "
                    "put a '# why' line directly above it"
                )
            else:
                exclusions.append(Exclusion(section, line, reason, number))
                reason = None
    return exclusions


def demangle(names):
    """Batch-demangle Swift symbol names, preserving order."""
    if not names:
        return []
    tool = os.environ.get("SWIFT_DEMANGLE", "swift-demangle")
    try:
        result = subprocess.run(
            [tool, "-compact"], input="\n".join(names), capture_output=True, text=True
        )
    except FileNotFoundError as error:
        raise ExclusionError(f"cannot run {tool}: {error}") from error

    demangled = result.stdout.splitlines()
    if len(demangled) != len(names):
        # Falling back to mangled names would disable every exclusion without
        # saying so, which is worse than no report at all.
        raise ExclusionError(
            f"{tool} returned {len(demangled)} names for {len(names)} symbols"
        )
    return demangled


def unmeasured(sources, files, dropped_paths, exclusions):
    """Split the --source files that no function record reaches into those an
    exclusion section names, with that exclusion, and those nobody named."""
    named, unnamed = [], []
    for source in sorted(sources):
        if source in files or source in dropped_paths:
            continue
        exclusion = next(
            (e for e in exclusions if e.section != "*" and source.endswith(e.section)), None
        )
        if exclusion:
            exclusion.hits += 1
            named.append((source, exclusion))
        else:
            unnamed.append(source)
    return named, unnamed


def matching(exclusions, file_path, demangled_name):
    for exclusion in exclusions:
        applies = exclusion.section == "*" or file_path.endswith(exclusion.section)
        if applies and exclusion.pattern.search(demangled_name):
            exclusion.hits += 1
            return exclusion
    return None


def line_hits(kept, excluded):
    """Which lines of a file count, and whether each ran, counted as `llvm-cov show` does.

    `kept` and `excluded` are the regions of the file's surviving and excluded
    functions. A code region has kind 0; the others describe expansions and
    gaps. For each line, the count is the larger of the innermost region
    active at the line's start and any kept region beginning on the line. When
    that innermost region is excluded and no kept region begins on the line,
    the line belongs to excluded code and is left out.
    """
    code = [(region, True) for region in kept if region[7] == 0]
    code += [(region, False) for region in excluded if region[7] == 0]
    lines = set()
    for region, _ in code:
        lines.update(range(region[0], region[2] + 1))

    hits = {}
    for line in lines:
        counts = [region[4] for region, is_kept in code if is_kept and region[0] == line]
        # Active at column 1: began on an earlier line and has not ended before it.
        wrapping = [
            (region, is_kept) for region, is_kept in code
            if region[0] < line and (region[2] > line or (region[2] == line and region[3] > 1))
        ]
        if wrapping:
            innermost, is_kept = max(wrapping, key=lambda pair: (pair[0][0], pair[0][1]))
            if is_kept:
                counts.append(innermost[4])
            elif not counts:
                continue
        if counts:
            hits[line] = max(counts) > 0
    return hits


def collect(data, exclusions, root, ignore):
    """Fold llvm-cov's function records into per-file totals.

    `llvm-cov export -ignore-filename-regex` filters the files array but not
    the functions array, which is what this reads, so test sources have to be
    filtered out again here.

    Paths are compared resolved, as `root` is. Xcode records a source by the
    path it was given, which can go through a symlink: a checkout under /tmp
    is recorded as /tmp/…, while the shell's working directory there is
    /private/tmp/…, so an unresolved comparison matched no file at all
    (measured, from a clone in a temporary folder).
    """
    files, dropped, regions, dropped_paths = {}, [], {}, set()
    functions = []
    for function in data["functions"]:
        if not function["filenames"]:
            continue
        path = os.path.realpath(function["filenames"][0])
        if (root is None or path.startswith(root)) and (ignore is None or not ignore.search(path)):
            functions.append((function, path))
    for (function, path), name in zip(functions, demangle([f["name"] for f, _ in functions])):
        kept, excluded = regions.setdefault(path, ([], []))
        if exclusion := matching(exclusions, path, name):
            dropped.append((name, exclusion))
            dropped_paths.add(path)
            excluded.extend(function["regions"])
            continue
        kept.extend(function["regions"])
        stats = files.setdefault(
            path, {"regions": 0, "regions_covered": 0, "functions": 0,
                   "functions_covered": 0, "lines": {}, "never_ran": []}
        )
        stats["functions"] += 1
        stats["functions_covered"] += 1 if function["count"] > 0 else 0
        if function["count"] == 0:
            stats["never_ran"].append(name)
        for region in function["regions"]:
            if region[7] != 0:
                continue
            stats["regions"] += 1
            stats["regions_covered"] += 1 if region[4] > 0 else 0
    for path, stats in files.items():
        stats["lines"] = line_hits(*regions[path])
    return files, dropped, dropped_paths


PRIVATE_DISCRIMINATOR = re.compile(r"\((\w+) in _[0-9A-F]{16,}\)")
OPAQUE_TYPE = re.compile(r"<<opaque return type of [^>]*>>(\.\d+)?\??")


def module_prefix(modules):
    """The pattern for a module name that starts a qualified path, or None.

    Only a name at the start of a path is the module, so that a type named
    like its module keeps its name: in `Core.Core.init`, only the first
    `Core.` goes.
    """
    if not modules:
        return None
    names = "|".join(re.escape(module) for module in modules)
    return re.compile(rf"(?<![\w.])(?:{names})\.")


def readable(name, prefix=None):
    """Shorten a demangled name to the part a person needs.

    llvm-cov's names carry private discriminators, opaque-type placeholders and
    whole chains of nested closures. One of them ran to 260 characters. What
    matters is which function it belongs to.
    """
    name = PRIVATE_DISCRIMINATOR.sub(r"\1", name)
    name = OPAQUE_TYPE.sub("…", name)
    # Nested closures read outside-in; the owner is the last "in" clause.
    kind = None
    if " in " in name:
        head, owner = name.split(" in ", 1)
        name = owner.split(" in ")[-1].strip()
        kind = "closure" if head.lstrip().startswith(("closure", "implicit closure")) else head.split()[0]
    if prefix:
        name = prefix.sub("", name, count=1)
    name = re.sub(r"\s*:\s*(some|Swift\.\w+|\(\))$", "", name)  # trailing return type
    name = re.sub(r"\s+", " ", name).strip()
    return f"{name}  ({kind})" if kind else name


def percentage(covered, total):
    return "     -" if total == 0 else f"{100.0 * covered / total:5.1f}%"


def report(files, dropped, named, unnamed, root, prefix, label, minimum, verbose, exclusions_only,
           uncovered=False, badge=None):
    title = f"Coverage: {label}" if label else "Coverage"
    header = f"{'File':<52} {'Lines':>8} {'Regions':>9} {'Functions':>10}"
    if not exclusions_only:
        print(f"{title} (lines and regions derived from function regions)")
        print(header)
        print("─" * len(header))

    totals = dict.fromkeys(("lc", "lt", "rc", "rt", "fc", "ft"), 0)
    for path in sorted(files, key=lambda p: shown(p, root)):
        if exclusions_only:
            break
        stats = files[path]
        lines_total = len(stats["lines"])
        lines_covered = sum(1 for hit in stats["lines"].values() if hit)
        totals["lc"] += lines_covered
        totals["lt"] += lines_total
        totals["rc"] += stats["regions_covered"]
        totals["rt"] += stats["regions"]
        totals["fc"] += stats["functions_covered"]
        totals["ft"] += stats["functions"]
        print(
            f"{shown(path, root):<52} "
            f"{percentage(lines_covered, lines_total):>8} "
            f"{percentage(stats['regions_covered'], stats['regions']):>9} "
            f"{percentage(stats['functions_covered'], stats['functions']):>10}"
        )

    if exclusions_only:
        report_exclusions(dropped, named, root, prefix, verbose)
        return True

    print("─" * len(header))
    print(
        f"{'TOTAL':<52} "
        f"{percentage(totals['lc'], totals['lt']):>8} "
        f"{percentage(totals['rc'], totals['rt']):>9} "
        f"{percentage(totals['fc'], totals['ft']):>10}"
    )

    def finish(passed):
        if badge:
            write_badge(badge, totals, passed)
        return passed

    if uncovered:
        report_uncovered(files, root, prefix)

    report_exclusions(dropped, named, root, prefix, verbose)

    # A source no test reaches and no exclusion names would otherwise be left
    # out of the table without a word, and the total would read as the
    # project's when it is only part of it.
    if unnamed:
        print("\nerror: no test reaches these sources, and no exclusion names them:")
        for path in unnamed:
            print(f"  {shown(path, root)}")
        return finish(False)

    # Nothing measured is a failure, not a pass: with no lines there is no
    # percentage to hold against the floor, and an empty table exiting 0 reads
    # as success. It happened when --root matched no source file.
    if totals["lt"] == 0:
        print("\nerror: no lines were measured: check that --root and --ignore "
              "leave the sources in the report")
        return finish(False)

    if minimum is not None:
        below = [
            f"{kind} coverage {100.0 * covered / total:.1f}%"
            for kind, covered, total in (
                ("line", totals["lc"], totals["lt"]),
                ("region", totals["rc"], totals["rt"]),
                ("function", totals["fc"], totals["ft"]),
            )
            if total and 100.0 * covered / total < minimum
        ]
        if below:
            print(f"\n{', '.join(below)} below the required {minimum:.1f}%")
            return finish(False)
    return finish(True)


def write_badge(path, totals, passed):
    """Write a shields.io endpoint badge to path: the line coverage as its
    message, green when every check passed and red when one failed."""
    message = "unmeasured" if totals["lt"] == 0 else f"{100.0 * totals['lc'] / totals['lt']:.1f}%"
    badge = {"schemaVersion": 1, "label": "Linux coverage", "message": message,
             "color": "brightgreen" if passed else "red"}
    with open(path, "w") as file:
        file.write(json.dumps(badge) + "\n")


def report_uncovered(files, root, prefix):
    """List, for each file with something uncovered, the lines that never ran,
    as ranges, and the functions that never ran, names shortened."""
    gaps = [
        (path, sorted(line for line, hit in stats["lines"].items() if not hit), stats["never_ran"])
        for path, stats in files.items()
    ]
    gaps = [(path, lines, never_ran) for path, lines, never_ran in gaps if lines or never_ran]
    if not gaps:
        print("\nNothing uncovered.")
        return
    print("\nUncovered, by file:")
    for path, lines, never_ran in sorted(gaps, key=lambda gap: shown(gap[0], root)):
        print(f"  {shown(path, root)}")
        if lines:
            print(f"       lines {line_ranges(lines)}")
        for name in sorted({readable(name, prefix) for name in never_ran}):
            print(f"       · never ran: {name}")


def line_ranges(lines):
    """Sorted line numbers as ranges: [3, 4, 5, 9] reads "3-5, 9"."""
    ranges = []
    for line in lines:
        if ranges and line == ranges[-1][1] + 1:
            ranges[-1][1] = line
        else:
            ranges.append([line, line])
    return ", ".join(str(first) if first == last else f"{first}-{last}" for first, last in ranges)


def shown(path, root):
    """`path` as the table shows it: relative to `root` when inside it."""
    return path[len(root):] if root and path.startswith(root) else path


def report_exclusions(dropped, named, root, prefix, verbose):
    if dropped:
        by_exclusion = {}
        for name, exclusion in dropped:
            by_exclusion.setdefault(exclusion, []).append(name)

        print(f"\nExcluded {len(dropped)} function(s) by {len(by_exclusion)} rule(s):")
        for exclusion, names in by_exclusion.items():
            where = "every file" if exclusion.section == "*" else exclusion.section
            print(f"  {len(names):3d}  {exclusion.source}  ({where})")
            print(f"       {exclusion.reason}")
            # A rule that matches this many functions may be broader than intended.
            if len(names) > 20 and not verbose:
                print(f"       ⚠︎ one rule, {len(names)} functions: check it is not too broad (--verbose to list)")
            if verbose:
                for name in sorted({readable(n, prefix) for n in names}):
                    print(f"       · {name}")
        if not verbose:
            print("  (--verbose lists them)")
    else:
        print("\nNo exclusions applied.")
    if named:
        print(f"\nNot measured, {len(named)} file(s), no test reaches them:")
        for path, exclusion in named:
            print(f"  {shown(path, root)}")
            print(f"       {exclusion.reason}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("exclusions", nargs="?", default="")
    parser.add_argument("--label", default="")
    parser.add_argument("--root", default=None)
    parser.add_argument("--ignore", default=None, help="regex of paths to leave out")
    parser.add_argument("--verbose", action="store_true", help="list every excluded function")
    parser.add_argument("--exclusions-only", action="store_true",
                        help="print the exclusions and skip the table")
    parser.add_argument("--uncovered", action="store_true",
                        help="list each file's uncovered lines and functions")
    parser.add_argument("--min", dest="minimum", type=float, default=None)
    parser.add_argument("--badge", default=None,
                        help="also write a shields.io endpoint badge (JSON) to this file")
    parser.add_argument("--source", dest="sources", action="append", default=[],
                        help="a source file the report must account for")
    parser.add_argument("--module", dest="modules", action="append", default=[],
                        help="a module name to shorten away in --verbose")
    arguments = parser.parse_args()

    try:
        exclusions = parse_exclusions(arguments.exclusions)
        data = json.load(sys.stdin)["data"][0]
        root = os.path.realpath(arguments.root) + os.sep if arguments.root else None
        ignore = re.compile(arguments.ignore) if arguments.ignore else None
        files, dropped, dropped_paths = collect(data, exclusions, root, ignore)
        sources = [os.path.realpath(source) for source in arguments.sources]
        named, unnamed = unmeasured(sources, files, dropped_paths, exclusions)
    except ExclusionError as error:
        print(f"error: {error}", file=sys.stderr)
        return 2

    # A pattern that matches nothing is either stale or wrong, and either way
    # it excludes nothing and reports nothing, which this tool exists to
    # prevent.
    unused = [e for e in exclusions if e.hits == 0]
    if unused:
        print("error: these exclusions matched nothing:", file=sys.stderr)
        for exclusion in unused:
            print(
                f"  {arguments.exclusions}:{exclusion.line_number}: "
                f"'{exclusion.source}' under '## {exclusion.section}'",
                file=sys.stderr,
            )
        return 2

    prefix = module_prefix(arguments.modules)
    return 0 if report(files, dropped, named, unnamed, root, prefix, arguments.label,
                       arguments.minimum, arguments.verbose, arguments.exclusions_only,
                       arguments.uncovered, arguments.badge) else 1


if __name__ == "__main__":
    sys.exit(main())
