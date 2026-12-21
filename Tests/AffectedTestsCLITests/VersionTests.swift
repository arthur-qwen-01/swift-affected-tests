import AffectedTestsCLI
import Foundation
import Testing

/// The package's version: what `--version` prints, and that CHANGELOG.md
/// names it as its newest release. Item 28 of TODOs-Archive.md.
@Suite struct VersionTests {
    @Test func versionPrintsTheVersion() throws {
        let run = try CommandTests.run(["--version"])
        #expect(run.status == 0)
        #expect(run.output == [Version.current])
        #expect(run.errors.isEmpty)
    }

    @Test func theVersionIsASemanticVersionWithoutAV() {
        #expect(Version.current.wholeMatch(of: /[0-9]+\.[0-9]+\.[0-9]+/) != nil)
    }

    @Test func theChangelogsNewestReleaseIsTheVersion() throws {
        let changelog = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("CHANGELOG.md")
        let text = try String(contentsOf: changelog, encoding: .utf8)
        let newest = text.split(separator: "\n").first { line in
            line.hasPrefix("## ")
        }
        #expect(newest == "## \(Version.current)")
    }
}
