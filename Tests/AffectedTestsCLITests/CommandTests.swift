@testable import AffectedTestsCore
import AffectedTestsCLI
import Foundation
import TestSupport
import Testing

@Suite struct CommandTests {
    @Test func helpWritesTheUsage() {
        let run = Self.run(["--help"])
        #expect(run.status == 0)
        #expect(run.output.first?.hasPrefix("USAGE: affected-tests [options]") == true)
        #expect(run.errors.isEmpty)
    }

    @Test func aWrongArgumentIsReportedAsAnError() {
        let run = Self.run(["--base"])
        #expect(run.status == 1)
        #expect(run.output.isEmpty)
        #expect(run.errors == ["error: --base needs a value"])
    }

    @Test func aChangedModuleFiltersItsImporters() throws {
        let package = try Self.package()
        defer {
            package.remove()
        }
        let run = try Self.run(package, changing: "Sources/Core/Core.swift")
        #expect(run.status == 0)
        #expect(run.output == ["--filter", #"^CoreTests\.(?:CoreTests)/"#])
    }

    @Test func aManifestChangeRunsEverything() throws {
        let package = try Self.package()
        defer {
            package.remove()
        }
        let run = try Self.run(package, changing: "Package.swift")
        #expect(run.status == 0)
        #expect(run.output.isEmpty)
    }

    @Test func regexWritesTheFilterAlone() throws {
        let package = try Self.package()
        defer {
            package.remove()
        }
        let run = try Self.run(package, changing: "Sources/Core/Core.swift", ["--format", "regex"])
        #expect(run.status == 0)
        #expect(run.output == [#"^CoreTests\.(?:CoreTests)/"#])
    }

    @Test func regexExitsWithThreeWhenNothingRuns() throws {
        let package = try Self.package()
        defer {
            package.remove()
        }
        let run = try Self.run(package, changing: "README.md", ["--format", "regex"])
        #expect(run.status == 3)
        #expect(run.output.isEmpty)
    }

    @Test func jsonWritesTheSelection() throws {
        let package = try Self.package()
        defer {
            package.remove()
        }
        let run = try Self.run(package, changing: "Sources/Core/Core.swift", ["--format", "json"])
        let json = try #require(run.output.first)
        let object = try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any]
        #expect(object?["changedModules"] as? [String] == ["Core"])
        #expect(object?["filter"] as? String == #"^CoreTests\.(?:CoreTests)/"#)
    }

    @Test func explainWritesTheExplanation() throws {
        let package = try Self.package()
        defer {
            package.remove()
        }
        let run = try Self.run(package, changing: "Sources/Core/Core.swift", ["--format", "explain"])
        #expect(run.output.first?.hasPrefix("Changed modules: Core") == true)
        #expect(run.errors.isEmpty)
    }

    @Test func explainAddsTheExplanationToTheErrors() throws {
        let package = try Self.package()
        defer {
            package.remove()
        }
        let run = try Self.run(package, changing: "Sources/Core/Core.swift", ["--explain"])
        #expect(run.output == ["--filter", #"^CoreTests\.(?:CoreTests)/"#])
        #expect(run.errors.first?.hasPrefix("Changed modules: Core") == true)
    }

    @Test func changedFilesCanComeFromStandardInput() throws {
        let package = try Self.package()
        defer {
            package.remove()
        }
        let model = package.path(of: "model.json")
        let arguments = ["--model", model, "--changed-files", "-"]
        let run = Self.run(arguments, input: "\n  Sources/Core/Core.swift  \n\n")
        #expect(run.output == ["--filter", #"^CoreTests\.(?:CoreTests)/"#])
    }

    @Test func anAbsoluteChangedFileIsTakenAsItIs() throws {
        let package = try Self.package()
        defer {
            package.remove()
        }
        let run = try Self.run(package, changing: package.path(of: "Sources/Core/Core.swift"))
        #expect(run.output == ["--filter", #"^CoreTests\.(?:CoreTests)/"#])
    }

    @Test func aModelThatCannotBeReadIsAnError() {
        let run = Self.run(["--model", "/nonexistent/model.json", "--changed-files", "-"])
        #expect(run.status == 1)
        #expect(run.errors == ["error: cannot read /nonexistent/model.json"])
    }

    @Test func aModelThatIsNotJSONIsAnError() throws {
        let directory = try TemporaryDirectory()
        defer {
            directory.remove()
        }
        let model = try directory.write("not json", to: "model.json")
        let run = Self.run(["--model", model, "--changed-files", "-"])
        #expect(run.status == 1)
        #expect(run.errors.first?.hasPrefix("error: ") == true)
    }

    @Test func withoutAModelOrChangedFilesItAsksSwiftPMAndGit() throws {
        let package = try Self.package()
        defer {
            package.remove()
        }
        try package.write(Self.manifest, to: "Package.swift")
        let git = ["git", "-c", "user.name=Test", "-c", "user.email=test@example.invalid", "-c", "commit.gpgsign=false"]
        _ = try Shell.run(["git", "init", "-q"], in: package.path)
        _ = try Shell.run(["git", "add", "."], in: package.path)
        _ = try Shell.run(git + ["commit", "-q", "-m", "base"], in: package.path)
        try package.write("public let core = 2\n", to: "Sources/Core/Core.swift")
        let run = Self.run(["--package-path", package.path])
        #expect(run.status == 0)
        #expect(run.output == ["--filter", #"^CoreTests\.(?:CoreTests)/"#])
    }

    @Test func consoleWritesThroughTheClosuresItIsGiven() {
        var written: [String] = []
        let console = Console(
            write: { line in
                written.append("out: " + line)
            },
            writeError: { line in
                written.append("err: " + line)
            },
            readInput: {
                Data("input".utf8)
            }
        )
        console.write("a")
        console.writeError("b")
        #expect(written == ["out: a", "err: b"])
        #expect(console.readInput() == Data("input".utf8))
    }

    /// Runs the command on `package`'s model, with `file` changed, given
    /// relative to the package root or absolute.
    static func run(_ package: TemporaryDirectory, changing file: String, _ arguments: [String] = []) throws -> Run {
        let model = package.path(of: "model.json")
        let changes = try package.write(file + "\n", to: "changes.txt")
        return Self.run(["--model", model, "--changed-files", changes] + arguments)
    }

    /// Runs the command with `arguments`, and `input` as its standard input.
    static func run(_ arguments: [String], input: String = "") -> Run {
        var output: [String] = []
        var errors: [String] = []
        let console = Console(
            write: { line in
                output.append(line)
            },
            writeError: { line in
                errors.append(line)
            },
            readInput: {
                Data(input.utf8)
            }
        )
        let status = Command.run(arguments, console: console)
        return Run(status: status, output: output, errors: errors)
    }

    /// A package with a library `Core` and a test target `CoreTests` that
    /// imports it, and its model in `model.json`.
    static func package() throws -> TemporaryDirectory {
        let package = try TemporaryDirectory()
        let core = try package.write("public let core = 1\n", to: "Sources/Core/Core.swift")
        let test = try package.write("import Testing\nimport Core\n@Suite struct CoreTests {}\n", to: "Tests/CoreTests/CoreTests.swift")
        let model = PackageModel(
            root: package.path,
            targets: [
                PackageModel.Target(name: "Core", moduleName: "Core", kind: .library, directory: package.path(of: "Sources/Core"), sources: [core], dependencies: []),
                PackageModel.Target(name: "CoreTests", moduleName: "CoreTests", kind: .test, directory: package.path(of: "Tests/CoreTests"), sources: [test], dependencies: ["Core"]),
            ]
        )
        let json = try JSONEncoder().encode(model)
        _ = try package.write(String(decoding: json, as: UTF8.self), to: "model.json")
        return package
    }

    static let manifest = """
        // swift-tools-version:5.9
        import PackageDescription

        let package = Package(
            name: "Sample",
            targets: [
                .target(name: "Core"),
                .testTarget(name: "CoreTests", dependencies: ["Core"]),
            ]
        )
        """
}


/// What a run of the command left behind.
struct Run {
    init(status: Int32, output: [String], errors: [String]) {
        self.status = status
        self.output = output
        self.errors = errors
    }

    let status: Int32
    let output: [String]
    let errors: [String]
}
