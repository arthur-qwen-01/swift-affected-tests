@testable import AffectedTestsCore
import TestSupport
import Testing

/// Package layout used by these tests:
///
///   Core  <-  Feature  <-  App(executable)
///   Other
///   CoreTests     imports Core
///   FeatureTests  FeatureTests.swift imports Feature, OtherTests.swift imports Other,
///                 Fixtures.swift is a helper, Resources/sample.json is a fixture
@Suite struct SelectorTests {
    @Test func leafModuleChangeSelectsOnlyItsImporters() {
        let s = self.select(["/pkg/Sources/Other/Other.swift"])
        #expect(s.affectedModules == ["Other"])
        #expect(s.testTargets.map(\.target) == ["FeatureTests"])
        #expect(s.testTargets[0].types == ["OtherTests"])
        #expect(s.filterRegex == #"^FeatureTests\.(?:OtherTests)/"#)
    }

    @Test func coreChangePropagatesToDependents() {
        let s = self.select(["/pkg/Sources/Core/Core.swift"])
        #expect(s.changedModules == ["Core"])
        #expect(s.affectedModules == ["App", "Core", "Feature"])
        #expect(s.filterRegex == #"^CoreTests\.(?:AddTests)/|^CoreTests\.(?:freeAdd)\(|^FeatureTests\.(?:DoubleTests)/"#)
    }

    @Test func changedTestFileRunsItsOwnTests() {
        let s = self.select(["/pkg/Tests/CoreTests/CoreTests.swift"])
        #expect(s.affectedModules.isEmpty)
        #expect(s.testTargets.map(\.target) == ["CoreTests"])
        #expect(!s.testTargets[0].all)
    }

    @Test(arguments: ["/pkg/Tests/FeatureTests/Fixtures.swift", "/pkg/Tests/FeatureTests/Resources/sample.json"])
    func helperOrFixtureChangeRunsWholeTestTarget(file: String) {
        let s = self.select([file])
        #expect(s.testTargets.count == 1)
        #expect(s.testTargets[0].all)
        #expect(s.filterRegex == #"^FeatureTests\."#)
    }

    @Test(arguments: ["/pkg/Package.swift", "/pkg/Package.resolved", "/pkg/Package@swift-6.0.swift"])
    func manifestChangeRunsEverything(file: String) {
        let s = self.select([file, "/pkg/Sources/Other/Other.swift"])
        #expect(s.runAllReason != nil)
        #expect(s.swiftTestArguments.isEmpty)
    }

    @Test func unownedFilesAreIgnoredByDefault() {
        let s = self.select(["/pkg/README.md"])
        #expect(s.runsNothing)
        #expect(s.ignoredFiles == ["README.md"])
        #expect(s.swiftTestArguments == ["--skip", ".*"])
    }

    @Test func unownedFilesCanRunEverything() {
        let options = SelectorOptions(runAllOnUnownedFiles: true)
        #expect(self.select(["/pkg/README.md"], options: options).runAllReason != nil)
    }

    @Test func resourceInSourceTargetCountsAsModuleChange() {
        let s = self.select(["/pkg/Sources/Feature/Resources/data.json"])
        #expect(s.changedModules == ["Feature"])
        #expect(s.testTargets.map(\.target) == ["FeatureTests"])
        #expect(s.testTargets[0].types == ["DoubleTests"])
    }

    @Test func deletedSourceFileStillMapsToItsTarget() {
        let s = self.select(["/pkg/Sources/Core/Removed.swift"])
        #expect(s.changedModules == ["Core"])
    }

    @Test func optionsDefaultToTheManifestsAndIgnoringUnownedFiles() {
        let options = SelectorOptions()
        #expect(!options.runAllOnUnownedFiles)
        #expect(options.runAllFiles == ["Package.swift", "Package.resolved"])
    }

    @Test func selectorReadsTestFilesFromDiskByDefault() throws {
        let directory = try TemporaryDirectory()
        defer {
            directory.remove()
        }
        let source = try directory.write("public let core = 1\n", to: "Sources/Core/Core.swift")
        let test = try directory.write("import Testing\nimport Core\n@Test func core() {}\n", to: "Tests/CoreTests/CoreTests.swift")
        let targets: [PackageModel.Target] = [
            .init(name: "Core", moduleName: "Core", kind: .library, directory: directory.path(of: "Sources/Core"), sources: [source], dependencies: []),
            .init(name: "CoreTests", moduleName: "CoreTests", kind: .test, directory: directory.path(of: "Tests/CoreTests"), sources: [test], dependencies: ["Core"]),
        ]
        let selector = Selector(model: PackageModel(root: directory.path, targets: targets))
        let selection = selector.select(changedFiles: [source])
        #expect(selection.filterRegex == #"^CoreTests\.(?:core)\("#)
    }

    @Test func nestedSuitesRunTheWholeTestTarget() {
        let selector = Selector(model: Self.nestedModel) { path in
            Self.nestedFiles[path].map(SourceScanner.scan)
        }
        let selection = selector.select(changedFiles: ["/pkg/Tests/NestedTests/NestedTests.swift"])
        #expect(selection.testTargets.map(\.target) == ["NestedTests"])
        #expect(selection.testTargets[0].all)
        #expect(selection.filterRegex == #"^NestedTests\."#)
        #expect(selection.testTargets[0].reasons == [
            "Tests/NestedTests/NestedTests.swift: test file changed; declares names the filter cannot match, running the whole target",
        ])
    }

    func select(_ changed: [String], options: SelectorOptions = .init()) -> Selection {
        let selector = Selector(model: Self.model, options: options) { path in
            Self.files[path].map(SourceScanner.scan)
        }
        return selector.select(changedFiles: changed)
    }

    static let root = "/pkg"
    static let model = PackageModel(
        root: Self.root,
        targets: [
            .init(name: "Core", moduleName: "Core", kind: .library, directory: "/pkg/Sources/Core", sources: ["/pkg/Sources/Core/Core.swift"], dependencies: []),
            .init(name: "Feature", moduleName: "Feature", kind: .library, directory: "/pkg/Sources/Feature", sources: ["/pkg/Sources/Feature/Feature.swift"], dependencies: ["Core"]),
            .init(name: "App", moduleName: "App", kind: .executable, directory: "/pkg/Sources/App", sources: ["/pkg/Sources/App/main.swift"], dependencies: ["Feature"]),
            .init(name: "Other", moduleName: "Other", kind: .library, directory: "/pkg/Sources/Other", sources: ["/pkg/Sources/Other/Other.swift"], dependencies: []),
            .init(name: "CoreTests", moduleName: "CoreTests", kind: .test, directory: "/pkg/Tests/CoreTests", sources: ["/pkg/Tests/CoreTests/CoreTests.swift"], dependencies: ["Core"]),
            .init(
                name: "FeatureTests",
                moduleName: "FeatureTests",
                kind: .test,
                directory: "/pkg/Tests/FeatureTests",
                sources: [
                    "/pkg/Tests/FeatureTests/FeatureTests.swift",
                    "/pkg/Tests/FeatureTests/OtherTests.swift",
                    "/pkg/Tests/FeatureTests/Fixtures.swift",
                ],
                dependencies: ["Feature", "Other"]
            ),
        ]
    )

    /// Layout for `nestedSuitesRunTheWholeTestTarget`: one test target whose
    /// only file declares its suite inside another type, which a filter of
    /// top-level names cannot match.
    static let nestedModel = PackageModel(
        root: Self.root,
        targets: [
            .init(name: "NestedTests", moduleName: "NestedTests", kind: .test, directory: "/pkg/Tests/NestedTests", sources: ["/pkg/Tests/NestedTests/NestedTests.swift"], dependencies: []),
        ]
    )

    static let nestedFiles: [String: String] = [
        "/pkg/Tests/NestedTests/NestedTests.swift": """
            import Testing
            enum Outer {
                @Suite struct Inner { @Test func something() {} }
            }
            """,
    ]

    static let files: [String: String] = [
        "/pkg/Tests/CoreTests/CoreTests.swift": """
            import Testing
            @testable import Core
            @Suite struct AddTests { @Test func adds() {} }
            @Test func freeAdd() {}
            """,
        "/pkg/Tests/FeatureTests/FeatureTests.swift": """
            import XCTest
            import Feature
            final class DoubleTests: XCTestCase { func testDouble() {} }
            """,
        "/pkg/Tests/FeatureTests/OtherTests.swift": """
            import Testing
            import Other
            struct OtherTests { @Test func other() {} }
            """,
        "/pkg/Tests/FeatureTests/Fixtures.swift": """
            import Foundation
            enum Fixtures { static let n = 1 }
            """,
    ]
}
