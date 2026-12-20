@testable import AffectedTestsCore
import Foundation
import TestSupport
import Testing

@Suite struct PackageModelTests {
    @Test func describeJSONMakesPathsAbsoluteAndKeepsDependencies() throws {
        let model = try PackageModel(describeJSON: Self.describeData)
        #expect(model.root == "/pkg")
        let library = try #require(model.target(named: "my-lib"))
        let expected = PackageModel.Target(
            name: "my-lib",
            moduleName: "my_lib",
            kind: .library,
            directory: "/pkg/Sources/my-lib",
            sources: ["/pkg/Sources/my-lib/A.swift", "/pkg/Sources/my-lib/Sub/B.swift"],
            dependencies: ["Core-Kit"]
        )
        #expect(library == expected)
    }

    @Test func describeJSONDerivesAMissingModuleName() throws {
        let model = try PackageModel(describeJSON: Self.describeData)
        let core = try #require(model.target(named: "Core-Kit"))
        #expect(core.moduleName == "Core_Kit")
        #expect(core.dependencies.isEmpty)
    }

    @Test func describeJSONMapsTargetTypesToKinds() throws {
        let model = try PackageModel(describeJSON: Self.describeData)
        let kinds = model.targets.map(\.kind)
        #expect(kinds == [.library, .library, .test, .executable, .macro, .plugin, .snippet, .other])
    }

    @Test func describeJSONThrowsOnTextThatIsNotJSON() {
        #expect(throws: (any Error).self) {
            try PackageModel(describeJSON: Data("warning: x\n{}".utf8))
        }
    }

    @Test func normalizedStandardizesEveryPath() {
        let target = PackageModel.Target(
            name: "Core",
            moduleName: "Core",
            kind: .library,
            directory: "/pkg/Sources/./Core/",
            sources: ["/pkg/Sources/Other/../Core/Core.swift"],
            dependencies: ["Base"]
        )
        let normalizedTarget = PackageModel.Target(
            name: "Core",
            moduleName: "Core",
            kind: .library,
            directory: "/pkg/Sources/Core",
            sources: ["/pkg/Sources/Core/Core.swift"],
            dependencies: ["Base"]
        )
        let model = PackageModel(root: "/pkg/", targets: [target])
        let expected = PackageModel(root: "/pkg", targets: [normalizedTarget])
        #expect(model.normalized() == expected)
    }

    @Test func targetNamedFindsATargetByItsName() {
        let target = PackageModel.Target(name: "Core", moduleName: "Core", kind: .library, directory: "/pkg/Sources/Core", sources: [], dependencies: [])
        let model = PackageModel(root: "/pkg", targets: [target])
        #expect(model.target(named: "Core") == target)
        #expect(model.target(named: "Missing") == nil)
    }

    @Test func containsTellsAPathInsideTheRootFromOneOutside() {
        let model = PackageModel(root: "/repo/tools/affected", targets: [])
        #expect(model.contains("/repo/tools/affected"))
        #expect(model.contains("/repo/tools/affected/Sources/Core/Core.swift"))
        #expect(model.contains("/repo/tools/affected/../affected/README.md"))
        #expect(!model.contains("/repo/tools/affected-other/README.md"))
        #expect(!model.contains("/repo/Sources/Core/Core.swift"))
    }

    @Test func describeReadsAPackageWithSwiftPM() throws {
        let directory = try TemporaryDirectory()
        defer {
            directory.remove()
        }
        try directory.write(Self.manifest, to: "Package.swift")
        let source = try directory.write("public let tiny = 1\n", to: "Sources/Tiny/Tiny.swift")
        let model = try PackageModel.describe(packageAt: directory.path)
        let tiny = try #require(model.target(named: "Tiny"))
        #expect(model.root == directory.path)
        #expect(tiny.kind == .library)
        #expect(tiny.sources == [source])
    }

    @Test(arguments: [
        ("warning: old toolchain\n{\"name\": \"A\"}\n", "{\"name\": \"A\"}\n"),
        ("{}", "{}"),
        ("no JSON here", "no JSON here"),
    ])
    func jsonInDescribeOutputStartsAtTheFirstBrace(output: String, expected: String) {
        let json = PackageModel.json(inDescribeOutput: output)
        #expect(String(decoding: json, as: UTF8.self) == expected)
    }

    @Test func describeThrowsOutsideAPackage() throws {
        let directory = try TemporaryDirectory()
        defer {
            directory.remove()
        }
        #expect(throws: ShellError.self) {
            try PackageModel.describe(packageAt: directory.path)
        }
    }

    static let describeJSON = """
        {
          "name": "Sample",
          "path": "/pkg",
          "targets": [
            {"name": "my-lib", "c99name": "my_lib", "type": "library", "path": "Sources/my-lib",
             "sources": ["A.swift", "Sub/B.swift"], "target_dependencies": ["Core-Kit"]},
            {"name": "Core-Kit", "type": "regular", "path": "Sources/Core", "sources": ["Core.swift"]},
            {"name": "AppTests", "c99name": "AppTests", "type": "test", "path": "Tests/AppTests", "sources": ["T.swift"]},
            {"name": "Tool", "type": "executable", "path": "Sources/Tool"},
            {"name": "Mac", "type": "macro", "path": "Sources/Mac"},
            {"name": "Plug", "type": "plugin", "path": "Plugins/Plug"},
            {"name": "Snip", "type": "snippet", "path": "Snippets"},
            {"name": "Bin", "type": "binary", "path": "Bin"}
          ]
        }
        """

    static let describeData = Data(Self.describeJSON.utf8)

    static let manifest = """
        // swift-tools-version:5.9
        import PackageDescription

        let package = Package(name: "Tiny", targets: [.target(name: "Tiny")])
        """
}
