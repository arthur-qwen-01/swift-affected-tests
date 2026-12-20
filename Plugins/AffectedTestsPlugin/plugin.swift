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
        let modelURL = URL(fileURLWithPath: context.pluginWorkDirectory.appending("package-model.json").string)
        try JSONSerialization.data(withJSONObject: model(of: context.package), options: [.prettyPrinted, .sortedKeys])
            .write(to: modelURL)

        let tool = try context.tool(named: "affected-tests")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool.path.string)
        process.arguments = ["--package-path", context.package.directory.string, "--model", modelURL.path] + arguments
        try process.run()
        process.waitUntilExit()
        switch process.terminationStatus {
        case 0: break
        case 3: throw ExitCode(3)   // --format regex: nothing to run
        case let status:
            Diagnostics.error("affected-tests exited with status \(status)")
            throw ExitCode(status)
        }
    }

    struct ExitCode: Error, CustomStringConvertible {
        var status: Int32
        init(_ s: Int32) { status = s }
        var description: String { status == 3 ? "no affected tests" : "affected-tests failed with exit code \(status)" }
    }

    /// Same shape as `PackageModel` in AffectedTestsCore.
    func model(of package: Package) -> [String: Any] {
        var targets: [[String: Any]] = []
        for target in package.targets {
            guard let module = target as? SourceModuleTarget else { continue }
            let kind: String
            switch module.kind {
            case .test: kind = "test"
            case .executable: kind = "executable"
            case .snippet: kind = "snippet"
            case .macro: kind = "macro"
            default: kind = "library"
            }
            let dependencies: [String] = target.dependencies.compactMap {
                if case .target(let t) = $0 { return t.name }
                return nil
            }
            targets.append([
                "name": target.name,
                "moduleName": module.moduleName,
                "kind": kind,
                "directory": target.directory.string,
                "sources": module.sourceFiles.map { $0.path.string },
                "dependencies": dependencies,
            ])
        }
        return ["root": package.directory.string, "targets": targets]
    }
}
