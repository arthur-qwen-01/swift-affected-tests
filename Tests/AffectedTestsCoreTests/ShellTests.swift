@testable import AffectedTestsCore
import Foundation
import TestSupport
import Testing

@Suite struct ShellTests {
    @Test func shellErrorDescribesTheCommandAndItsError() {
        let output = Shell.Output(status: 2, stdout: Data(), stderr: Data("  fatal: no such ref\n".utf8))
        let error = ShellError(arguments: ["git", "diff", "main...HEAD"], output: output)
        #expect(error.description == "`git diff main...HEAD` failed (exit 2): fatal: no such ref")
    }

    @Test func runReturnsTheOutputOfAProgram() throws {
        #expect(try Shell.run(["echo", "hello"], in: "/") == "hello\n")
    }

    @Test func runThrowsWhenAProgramFails() {
        #expect(throws: ShellError.self) {
            try Shell.run(["false"], in: "/")
        }
    }

    // Git reports paths under the repository's real path, which on macOS is
    // /private/var/… for a temporary directory, where TemporaryDirectory's
    // path is normalized. The selector normalizes both, so the tests do too.
    @Test func changedFilesListsWhatChangedSinceTheBase() throws {
        let repository = try Self.repository()
        defer {
            repository.remove()
        }
        let changed = try Git.changedFiles(in: repository.path, base: "base", includeUncommitted: false)
        #expect(changed.map(Paths.normalize) == [repository.path(of: "committed.txt")])
    }

    @Test func changedFilesCanAddUncommittedAndUntrackedFilesOnce() throws {
        let repository = try Self.repository()
        defer {
            repository.remove()
        }
        let changed = try Git.changedFiles(in: repository.path, base: "base", includeUncommitted: true)
        let expected = ["committed.txt", "uncommitted.txt", "untracked.txt"].map(repository.path(of:))
        #expect(changed.map(Paths.normalize) == expected)
    }

    /// A git repository with a tag `base`, a later commit that adds
    /// `committed.txt`, and since then `committed.txt` and `uncommitted.txt`
    /// changed and `untracked.txt` added.
    static func repository() throws -> TemporaryDirectory {
        let repository = try TemporaryDirectory()
        let git = ["git", "-c", "user.name=Test", "-c", "user.email=test@example.invalid", "-c", "commit.gpgsign=false"]
        try repository.write("1\n", to: "uncommitted.txt")
        _ = try Shell.run(["git", "init", "-q"], in: repository.path)
        _ = try Shell.run(["git", "add", "."], in: repository.path)
        _ = try Shell.run(git + ["commit", "-q", "-m", "base"], in: repository.path)
        _ = try Shell.run(["git", "tag", "base"], in: repository.path)
        try repository.write("1\n", to: "committed.txt")
        _ = try Shell.run(["git", "add", "."], in: repository.path)
        _ = try Shell.run(git + ["commit", "-q", "-m", "change"], in: repository.path)
        try repository.write("2\n", to: "committed.txt")
        try repository.write("2\n", to: "uncommitted.txt")
        try repository.write("1\n", to: "untracked.txt")
        return repository
    }
}
