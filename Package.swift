// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "affected-tests",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "affected-tests", targets: ["affected-tests"]),
        .plugin(name: "AffectedTestsPlugin", targets: ["AffectedTestsPlugin"]),
        .library(name: "AffectedTestsCore", targets: ["AffectedTestsCore"]),
    ],
    targets: [
        .target(name: "AffectedTestsCore"),
        .executableTarget(name: "affected-tests", dependencies: ["AffectedTestsCore"]),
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
        .testTarget(name: "AffectedTestsCoreTests", dependencies: ["AffectedTestsCore"]),
    ]
)
