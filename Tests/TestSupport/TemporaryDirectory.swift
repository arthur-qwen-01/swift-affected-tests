import Foundation

/// A new, empty directory under the system's temporary directory, for one
/// test. Its path has its symlinks resolved, as `Paths.normalize(_:)` resolves
/// them.
public struct TemporaryDirectory: Sendable {
    public init() throws {
        let base = FileManager.default.temporaryDirectory
        let url = base.appendingPathComponent("affected-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        let resolved = url.resolvingSymlinksInPath()
        self.path = resolved.path
    }

    /// Writes `contents` to `relative`, creating the directories it needs, and
    /// returns its absolute path.
    @discardableResult
    public func write(_ contents: String, to relative: String) throws -> String {
        let path = self.path(of: relative)
        let url = URL(fileURLWithPath: path)
        let directory = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data(contents.utf8).write(to: url)
        return path
    }

    /// The absolute path of `relative` in this directory.
    public func path(of relative: String) -> String {
        self.path + "/" + relative
    }

    /// Removes the directory and everything in it.
    public func remove() {
        try? FileManager.default.removeItem(atPath: self.path)
    }

    public let path: String
}
