import AffectedTestsCore
import Foundation

/// The `affected-tests` command: reads its arguments, selects the tests a
/// change affects, writes them to a console, and gives the exit status.
public enum Command {
    /// Runs the command with `arguments`, the program's name left out, and
    /// returns its exit status: 0 for success, 1 for an error, 3 when
    /// `--format regex` has nothing to run.
    public static func run(_ arguments: [String], console: Console) -> Int32 {
        do {
            switch try Options.parse(arguments) {
            case .help:
                console.write(Options.usage)
                return 0
            case .run(let options):
                return try Self.run(options, console: console)
            }
        } catch {
            console.writeError("error: \(error)")
            return 1
        }
    }

    /// Selects the tests for `options` and writes them.
    static func run(_ options: Options, console: Console) throws -> Int32 {
        let packagePath = URL(fileURLWithPath: options.packagePath).standardizedFileURL.path
        let model = try Self.loadModel(options, packagePath: packagePath)
        let changed = try Self.changedFiles(options, packagePath: packagePath, model: model, console: console)
        let selectorOptions = SelectorOptions(runAllOnUnownedFiles: options.runAllOnUnowned)
        let selector = Selector(model: model, options: selectorOptions)
        let selection = selector.select(changedFiles: changed)
        if options.explain {
            console.writeError(selection.explanation)
        }
        for line in try Self.output(of: selection, format: options.format) {
            console.write(line)
        }
        // Exits with 3 when `--format regex` has nothing to run, so a script
        // can tell "nothing" from "everything", which both print nothing.
        return options.format == "regex" && selection.runsNothing ? 3 : 0
    }

    /// The package model: from `--model` when given, otherwise from
    /// `swift package describe`.
    static func loadModel(_ options: Options, packagePath: String) throws -> PackageModel {
        guard let modelPath = options.modelPath else {
            return try PackageModel.describe(packageAt: packagePath)
        }
        guard let data = FileManager.default.contents(atPath: modelPath) else {
            throw CommandError("cannot read \(modelPath)")
        }
        return try JSONDecoder().decode(PackageModel.self, from: data)
    }

    /// The changed files: from `--changed-files` when given, otherwise from
    /// git. Relative paths from `--changed-files` are resolved against the
    /// base `base(ofChangedFiles:)` gives.
    static func changedFiles(_ options: Options, packagePath: String, model: PackageModel, console: Console) throws -> [String] {
        guard let path = options.changedFilesPath else {
            return try Git.changedFiles(
                in: packagePath,
                base: options.base ?? "HEAD",
                includeUncommitted: options.includeUncommitted || options.base == nil
            )
        }
        let data = try Self.contents(ofChangedFiles: path, console: console)
        let text = String(decoding: data, as: UTF8.self)
        let lines = text.split(whereSeparator: \.isNewline).map { line in
            line.trimmingCharacters(in: .whitespaces)
        }
        let paths = lines.filter { line in
            !line.isEmpty
        }
        let base = Self.base(ofChangedFiles: model)
        return paths.map { path in
            path.hasPrefix("/") ? path : base + "/" + path
        }
    }

    /// What relative paths in `--changed-files` are relative to: the top
    /// level of the git working tree that holds the package, since git and CI
    /// providers name changed files from there, or the package root when the
    /// package is in no git working tree.
    static func base(ofChangedFiles model: PackageModel) -> String {
        (try? Git.topLevel(of: model.root)) ?? model.root
    }

    /// The list `--changed-files` names: standard input for `-`, else the file.
    /// A file that can't be read is an error, not an empty list, which would
    /// select no tests.
    static func contents(ofChangedFiles path: String, console: Console) throws -> Data {
        guard path != "-" else {
            return console.readInput()
        }
        guard let data = FileManager.default.contents(atPath: path) else {
            throw CommandError("cannot read \(path)")
        }
        return data
    }

    /// The lines to print for `format`.
    static func output(of selection: Selection, format: String) throws -> [String] {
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
}


/// An error the command reports as `error: <message>`.
struct CommandError: Error, CustomStringConvertible {
    init(_ message: String) {
        self.message = message
    }

    let message: String

    var description: String {
        self.message
    }
}
