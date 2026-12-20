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

    // Git quotes a name with a non-ASCII character or a double quote, and
    // escapes those characters, unless it is asked for names ending in NUL.
    @Test(arguments: ["café", "with space", "say \"hi\""])
    func changedFilesKeepsNamesAsTheyAre(name: String) throws {
        let files = Files(
            committed: "committed \(name).txt",
            uncommitted: "uncommitted \(name).txt",
            untracked: "untracked \(name).txt"
        )
        let repository = try Self.repository(files)
        defer {
            repository.remove()
        }
        let changed = try Git.changedFiles(in: repository.path, base: "base", includeUncommitted: true)
        let expected = [files.committed, files.uncommitted, files.untracked].map(repository.path(of:))
        #expect(changed.map(Paths.normalize) == expected)
    }

    /// A git repository with a tag `base`, a later commit that adds
    /// `files.committed`, and since then `files.committed` and
    /// `files.uncommitted` changed and `files.untracked` added.
    static func repository(_ files: Files = Files()) throws -> TemporaryDirectory {
        let repository = try TemporaryDirectory()
        let git = ["git", "-c", "user.name=Test", "-c", "user.email=test@example.invalid", "-c", "commit.gpgsign=false"]
        try repository.write("1\n", to: files.uncommitted)
        _ = try Shell.run(["git", "init", "-q"], in: repository.path)
        _ = try Shell.run(["git", "add", "."], in: repository.path)
        _ = try Shell.run(git + ["commit", "-q", "-m", "base"], in: repository.path)
        _ = try Shell.run(["git", "tag", "base"], in: repository.path)
        try repository.write("1\n", to: files.committed)
        _ = try Shell.run(["git", "add", "."], in: repository.path)
        _ = try Shell.run(git + ["commit", "-q", "-m", "change"], in: repository.path)
        try repository.write("2\n", to: files.committed)
        try repository.write("2\n", to: files.uncommitted)
        try repository.write("1\n", to: files.untracked)
        return repository
    }

    /// The names of the files `repository(_:)` changes, one of each kind.
    struct Files {
        init(committed: String = "committed.txt", uncommitted: String = "uncommitted.txt", untracked: String = "untracked.txt") {
            self.committed = committed
            self.uncommitted = uncommitted
            self.untracked = untracked
        }

        let committed: String
        let uncommitted: String
        let untracked: String
    }
}
