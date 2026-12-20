import Foundation
import PackagePlugin

/// `swift package affected-tests [--base origin/main] [--format …]`
///
/// Hands SwiftPM's own view of the package to the `affected-tests` tool, so the
/// tool does not need to run `swift package describe` (which a plugin cannot do).
/// All arguments are forwarded to the tool.
@main
struct AffectedTestsPlugin: CommandPlugin {
    func performCommand(context: PluginContext, arguments: [String]) async throws {
        let modelPath = context.pluginWorkDirectory.appending("package-model.json").string
        let modelURL = URL(fileURLWithPath: modelPath)
        let model = self.model(of: context.package)
        let json = try JSONSerialization.data(withJSONObject: model, options: [.prettyPrinted, .sortedKeys])
        try json.write(to: modelURL)

        let tool = try context.tool(named: "affected-tests")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool.path.string)
        process.arguments = ["--package-path", context.package.directory.string, "--model", modelURL.path] + arguments
        // The tool's standard error comes back through a pipe; its standard
        // output goes straight through.
        // - SwiftPM shows everything a plugin writes, to either stream, on
        //   its own standard output; only a diagnostic reaches its standard
        //   error. Item 20 of TODOs-Archive.md.
        let errors = Pipe()
        process.standardError = errors
        try process.run()
        let errorText = String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        switch process.terminationStatus {
        case 0:
            // What `--explain` wrote, shown where it was before.
            FileHandle.standardError.write(Data(errorText.utf8))
        case 3:
            // `--format regex` found nothing to run.
            // - SwiftPM exits with 1 for any plugin that fails, whatever its
            //   status, so only this error's message tells it from an error.
            FileHandle.standardError.write(Data(errorText.utf8))
            throw ExitCode(3)
        case let status:
            Self.report(errors: errorText)
            throw ExitCode(status)
        }
    }

    /// Reports what the tool wrote to standard error when it failed as one
    /// diagnostic, without the `error: ` it begins with, which SwiftPM adds.
    /// A failure with no message, such as a crash, is reported as one too.
    static func report(errors text: String) {
        let message = Self.message(fromErrors: text)
        guard !message.isEmpty else {
            return Diagnostics.error("affected-tests failed without a message")
        }
        Diagnostics.error(message)
    }

    /// The tool's error message: `text` without surrounding whitespace and
    /// without a leading `error: `. It can span several lines, such as a
    /// failing git command's own message.
    static func message(fromErrors text: String) -> String {
        let message = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let prefix = "error: "
        guard message.hasPrefix(prefix) else {
            return message
        }
        return String(message.dropFirst(prefix.count))
    }

    /// Same shape as `PackageModel` in AffectedTestsCore.
    func model(of package: Package) -> [String: Any] {
        let targets = package.targets.compactMap { target in
            self.model(of: target)
        }
        return ["root": package.directory.string, "targets": targets]
    }

    /// Same shape as `PackageModel.Target` in AffectedTestsCore, or nil for a
    /// target that isn't a source module, such as a binary or system-library
    /// target, which the model leaves out.
    func model(of target: any Target) -> [String: Any]? {
        guard let module = target as? SourceModuleTarget else {
            return nil
        }
        let kind = switch module.kind {
        case .test:
            "test"
        case .executable:
            "executable"
        case .snippet:
            "snippet"
        case .macro:
            "macro"
        default:
            "library"
        }
        let dependencies = target.dependencies.compactMap { dependency in
            Self.targetName(of: dependency)
        }
        let sources = module.sourceFiles.map { file in
            file.path.string
        }
        return [
            "name": target.name,
            "moduleName": module.moduleName,
            "kind": kind,
            "directory": target.directory.string,
            "sources": sources,
            "dependencies": dependencies,
        ]
    }

    /// The name of the target a dependency names, or nil for a product.
    static func targetName(of dependency: TargetDependency) -> String? {
        guard case .target(let target) = dependency else {
            return nil
        }
        return target.name
    }
}


extension AffectedTestsPlugin {
    struct ExitCode: Error, CustomStringConvertible {
        init(_ status: Int32) {
            self.status = status
        }

        let status: Int32

        var description: String {
            if self.status == 3 {
                "no affected tests"
            } else {
                "affected-tests failed with exit code \(self.status)"
            }
        }
    }
}
