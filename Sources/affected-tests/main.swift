import AffectedTestsCore
import Foundation

let arguments = Array(CommandLine.arguments.dropFirst())
let options = parse(arguments)
let packagePath = URL(fileURLWithPath: options.packagePath).standardizedFileURL.path

do {
    let model = try loadModel(options, packagePath: packagePath)
    let changed = try changedFiles(options, packagePath: packagePath, model: model)
    let selectorOptions = SelectorOptions(runAllOnUnownedFiles: options.runAllOnUnowned)
    let selector = Selector(model: model, options: selectorOptions)
    let selection = selector.select(changedFiles: changed)
    if options.explain {
        printError(selection.explanation)
    }
    for line in try output(of: selection, format: options.format) {
        print(line)
    }
    // Exits with 3 when `--format regex` has nothing to run, so a script can
    // tell "nothing" from "everything", which both print nothing.
    if options.format == "regex" && selection.runsNothing {
        exit(3)
    }
} catch {
    fail("\(error)")
}


struct Options {
    init(
        base: String?,
        includeUncommitted: Bool,
        changedFilesPath: String?,
        packagePath: String,
        modelPath: String?,
        runAllOnUnowned: Bool,
        format: String,
        explain: Bool
    ) {
        self.base = base
        self.includeUncommitted = includeUncommitted
        self.changedFilesPath = changedFilesPath
        self.packagePath = packagePath
        self.modelPath = modelPath
        self.runAllOnUnowned = runAllOnUnowned
        self.format = format
        self.explain = explain
    }

    let base: String?
    let includeUncommitted: Bool
    let changedFilesPath: String?
    let packagePath: String
    let modelPath: String?
    let runAllOnUnowned: Bool
    let format: String
    let explain: Bool

    /// The text `--help` prints.
    static let usage = """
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
}


/// Writes `text` and a newline to standard error.
func printError(_ text: String) {
    let line = text + "\n"
    FileHandle.standardError.write(Data(line.utf8))
}


func fail(_ message: String) -> Never {
    printError("error: \(message)")
    exit(1)
}


func parse(_ arguments: [String]) -> Options {
    // Collects each option's value, the last one given winning, and the flags
    // given; then builds the options from them.
    var values: [String: String] = [:]
    var flags: Set<String> = []
    var iterator = arguments.makeIterator()

    func value(_ flag: String) -> String {
        guard let value = iterator.next() else {
            fail("\(flag) needs a value")
        }
        return value
    }

    while let argument = iterator.next() {
        switch argument {
        case "--base", "--changed-files", "--package-path", "--model":
            values[argument] = value(argument)
        case "--format":
            values[argument] = format(value(argument))
        case "--include-uncommitted", "--run-all-on-unowned", "--explain":
            flags.insert(argument)
        case "-h", "--help":
            print(Options.usage)
            exit(0)
        default:
            fail("unknown argument \(argument)\n\n\(Options.usage)")
        }
    }
    return Options(
        base: values["--base"],
        includeUncommitted: flags.contains("--include-uncommitted"),
        changedFilesPath: values["--changed-files"],
        packagePath: values["--package-path"] ?? FileManager.default.currentDirectoryPath,
        modelPath: values["--model"],
        runAllOnUnowned: flags.contains("--run-all-on-unowned"),
        format: values["--format"] ?? "args",
        explain: flags.contains("--explain")
    )
}


/// The value of `--format`, when it names a format the tool knows.
func format(_ value: String) -> String {
    guard ["args", "regex", "json", "explain"].contains(value) else {
        fail("unknown format \(value)")
    }
    return value
}


/// The package model: from `--model` when given, otherwise from
/// `swift package describe`.
func loadModel(_ options: Options, packagePath: String) throws -> PackageModel {
    guard let modelPath = options.modelPath else {
        return try PackageModel.describe(packageAt: packagePath)
    }
    guard let data = FileManager.default.contents(atPath: modelPath) else {
        fail("cannot read \(modelPath)")
    }
    return try JSONDecoder().decode(PackageModel.self, from: data)
}


/// The changed files: from `--changed-files` when given, otherwise from git.
/// Relative paths from `--changed-files` are resolved against the package root.
func changedFiles(_ options: Options, packagePath: String, model: PackageModel) throws -> [String] {
    guard let path = options.changedFilesPath else {
        return try Git.changedFiles(
            in: packagePath,
            base: options.base ?? "HEAD",
            includeUncommitted: options.includeUncommitted || options.base == nil
        )
    }
    let data = if path == "-" {
        FileHandle.standardInput.readDataToEndOfFile()
    } else {
        FileManager.default.contents(atPath: path) ?? Data()
    }
    let text = String(decoding: data, as: UTF8.self)
    let lines = text.split(whereSeparator: \.isNewline).map { line in
        line.trimmingCharacters(in: .whitespaces)
    }
    let paths = lines.filter { line in
        !line.isEmpty
    }
    return paths.map { path in
        path.hasPrefix("/") ? path : model.root + "/" + path
    }
}


/// The lines to print for `format`.
func output(of selection: Selection, format: String) throws -> [String] {
    switch format {
    case "regex":
        return [selection.filterRegex].compactMap { $0 }
    case "json":
        return [try selection.json()]
    case "explain":
        return [selection.explanation]
    default:
        return selection.swiftTestArguments
    }
}
