import Foundation

public struct ShellError: Error, CustomStringConvertible {
    public var command: String
    public var status: Int32
    public var stderr: String
    public var description: String { "`\(command)` failed (exit \(status)): \(stderr.trimmingCharacters(in: .whitespacesAndNewlines))" }
}

enum Shell {
    /// Runs a program found on PATH and returns its standard output.
    static func run(_ arguments: [String], in directory: String) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = arguments
        process.currentDirectoryURL = URL(fileURLWithPath: directory)
        let out = Pipe(), err = Pipe()
        process.standardOutput = out
        process.standardError = err
        try process.run()
        // Read before waiting so a full pipe cannot deadlock.
        let outData = out.fileHandleForReading.readDataToEndOfFile()
        let errData = err.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw ShellError(command: arguments.joined(separator: " "), status: process.terminationStatus, stderr: String(decoding: errData, as: UTF8.self))
        }
        return String(decoding: outData, as: UTF8.self)
    }
}

public enum Git {
    /// Files changed between the merge base of `base` and HEAD, optionally plus
    /// uncommitted and untracked files. Returns absolute paths.
    public static func changedFiles(in directory: String, base: String, includeUncommitted: Bool) throws -> [String] {
        let git = ["git", "--no-optional-locks"]
        let top = try Shell.run(git + ["rev-parse", "--show-toplevel"], in: directory)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        var relative: [String] = []
        relative += lines(try Shell.run(git + ["diff", "--name-only", "--no-renames", "\(base)...HEAD"], in: top))
        if includeUncommitted {
            relative += lines(try Shell.run(git + ["diff", "--name-only", "--no-renames", "HEAD"], in: top))
            relative += lines(try Shell.run(git + ["ls-files", "--others", "--exclude-standard"], in: top))
        }
        var seen: Set<String> = []
        return relative.map { Paths.join(top, $0) }.filter { seen.insert($0).inserted }
    }

    static func lines(_ s: String) -> [String] {
        s.split(separator: "\n").map(String.init).filter { !$0.isEmpty }
    }
}

extension PackageModel {
    /// Loads the model with `swift package describe --type json`.
    public static func describe(packageAt path: String) throws -> PackageModel {
        let json = try Shell.run(["swift", "package", "describe", "--type", "json"], in: path)
        // Older toolchains may print warnings before the JSON.
        let start = json.firstIndex(of: "{") ?? json.startIndex
        return try PackageModel(describeJSON: Data(json[start...].utf8))
    }
}
