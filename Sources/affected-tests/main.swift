import AffectedTestsCore
import Foundation

let usage = """
USAGE: affected-tests [options]

Selects the tests affected by a change, by correlating changed modules with the
test files that import them, and prints arguments for `swift test`.

CHANGES (default: uncommitted changes against HEAD)
  --base <ref>              Compare HEAD with the merge base of <ref> (e.g. origin/main).
  --include-uncommitted     Also include uncommitted and untracked files (default when --base is not given).
  --changed-files <file>    Read changed paths from a file, one per line ('-' for stdin).
                            Relative paths are resolved against the package root.

PACKAGE
  --package-path <dir>      Package root (default: current directory).
  --model <file>            Read the package model JSON instead of running `swift package describe`.

SELECTION
  --run-all-on-unowned      Run everything when a changed file in the package belongs to no target.

OUTPUT
  --format args             (default) One `swift test` argument per line: nothing = run all,
                            `--filter <regex>` = run a subset, `--skip .*` = run nothing.
  --format regex            Just the filter regex; prints nothing for "all" and "none" (see exit code).
  --format json             Full selection with reasons.
  --format explain          Human-readable explanation.
  --explain                 Also print the explanation to stderr.

EXIT CODES
  0 success, 1 error, 3 (only with --format regex) nothing to run.
"""

struct Options {
    var base: String?
    var includeUncommitted = false
    var changedFilesPath: String?
    var packagePath = FileManager.default.currentDirectoryPath
    var modelPath: String?
    var runAllOnUnowned = false
    var format = "args"
    var explain = false
}

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("error: \(message)\n".utf8))
    exit(1)
}

func parse(_ args: [String]) -> Options {
    var o = Options()
    var it = args.makeIterator()
    func value(_ flag: String) -> String {
        guard let v = it.next() else { fail("\(flag) needs a value") }
        return v
    }
    while let arg = it.next() {
        switch arg {
        case "--base": o.base = value(arg)
        case "--include-uncommitted": o.includeUncommitted = true
        case "--changed-files": o.changedFilesPath = value(arg)
        case "--package-path": o.packagePath = value(arg)
        case "--model": o.modelPath = value(arg)
        case "--run-all-on-unowned": o.runAllOnUnowned = true
        case "--format": o.format = value(arg)
        case "--explain": o.explain = true
        case "-h", "--help": print(usage); exit(0)
        default: fail("unknown argument \(arg)\n\n\(usage)")
        }
    }
    guard ["args", "regex", "json", "explain"].contains(o.format) else { fail("unknown format \(o.format)") }
    return o
}

let options = parse(Array(CommandLine.arguments.dropFirst()))
let packagePath = URL(fileURLWithPath: options.packagePath).standardizedFileURL.path

do {
    let model: PackageModel
    if let modelPath = options.modelPath {
        guard let data = FileManager.default.contents(atPath: modelPath) else { fail("cannot read \(modelPath)") }
        model = try JSONDecoder().decode(PackageModel.self, from: data)
    } else {
        model = try PackageModel.describe(packageAt: packagePath)
    }

    let changed: [String]
    if let path = options.changedFilesPath {
        let data = path == "-" ? FileHandle.standardInput.readDataToEndOfFile() : (FileManager.default.contents(atPath: path) ?? Data())
        changed = String(decoding: data, as: UTF8.self)
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .map { $0.hasPrefix("/") ? $0 : model.root + "/" + $0 }
    } else {
        changed = try Git.changedFiles(
            in: packagePath,
            base: options.base ?? "HEAD",
            includeUncommitted: options.includeUncommitted || options.base == nil
        )
    }

    var selectorOptions = SelectorOptions()
    selectorOptions.runAllOnUnownedFiles = options.runAllOnUnowned
    let selection = Selector(model: model, options: selectorOptions).select(changedFiles: changed)

    if options.explain {
        FileHandle.standardError.write(Data((selection.explanation + "\n").utf8))
    }
    switch options.format {
    case "regex":
        if let regex = selection.filterRegex { print(regex) }
        if selection.runsNothing { exit(3) }
    case "json":
        print(try selection.json())
    case "explain":
        print(selection.explanation)
    default:
        for argument in selection.swiftTestArguments { print(argument) }
    }
} catch {
    fail("\(error)")
}
