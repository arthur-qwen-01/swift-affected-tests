// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "affected-tests",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "affected-tests", targets: ["affected-tests"]),
        .plugin(name: "AffectedTestsPlugin", targets: ["AffectedTestsPlugin"]),
        .library(name: "AffectedTestsCore", targets: ["AffectedTestsCore"]),
        .library(name: "AffectedTestsCLI", targets: ["AffectedTestsCLI"]),
    ],
    targets: [
        .target(name: "AffectedTestsCore"),
        .target(name: "AffectedTestsCLI", dependencies: ["AffectedTestsCore"]),
        .executableTarget(name: "affected-tests", dependencies: ["AffectedTestsCLI"]),
        .plugin(
            name: "AffectedTestsPlugin",
            capability: .command(
                intent: .custom(
                    verb: "affected-tests",
                    description: "Print a `swift test --filter` for the tests affected by changes since a git base."
                )
            ),
            dependencies: ["affected-tests"]
        ),
        .target(name: "TestSupport", path: "Tests/TestSupport"),
        .testTarget(name: "AffectedTestsCoreTests", dependencies: ["AffectedTestsCore", "TestSupport"]),
        .testTarget(name: "AffectedTestsCLITests", dependencies: ["AffectedTestsCLI", "AffectedTestsCore", "TestSupport"]),
    ]
)
