import Foundation

/// The parts of a SwiftPM package that test selection needs.
public struct PackageModel: Codable, Equatable {
    public enum Kind: String, Codable {
        case library, executable, test, macro, plugin, snippet, other
    }

    public struct Target: Codable, Equatable {
        /// Target name as written in Package.swift.
        public var name: String
        /// Module name (c99name), as used in `import` and in test identifiers.
        public var moduleName: String
        public var kind: Kind
        /// Absolute path of the target directory.
        public var directory: String
        /// Absolute paths of the target's source files.
        public var sources: [String]
        /// Names of targets in this package that this target depends on.
        public var dependencies: [String]

        public init(name: String, moduleName: String, kind: Kind, directory: String, sources: [String], dependencies: [String]) {
            self.name = name
            self.moduleName = moduleName
            self.kind = kind
            self.directory = directory
            self.sources = sources
            self.dependencies = dependencies
        }
    }

    /// Absolute path of the package root.
    public var root: String
    public var targets: [Target]

    public init(root: String, targets: [Target]) {
        self.root = root
        self.targets = targets
    }

    /// The same model with every path standardised and symlinks resolved.
    public func normalized() -> PackageModel {
        PackageModel(root: Paths.normalize(root), targets: targets.map { t in
            var t = t
            t.directory = Paths.normalize(t.directory)
            t.sources = t.sources.map(Paths.normalize)
            return t
        })
    }

    public func target(named name: String) -> Target? {
        targets.first { $0.name == name }
    }
}

// MARK: - `swift package describe --type json`

extension PackageModel {
    private struct Describe: Decodable {
        struct Target: Decodable {
            var name: String
            var c99name: String?
            var type: String
            var path: String
            var sources: [String]?
            var target_dependencies: [String]?
        }
        var path: String
        var targets: [Target]
    }

    /// Builds a model from the output of `swift package describe --type json`.
    public init(describeJSON data: Data) throws {
        let describe = try JSONDecoder().decode(Describe.self, from: data)
        let root = Paths.normalize(describe.path)
        self.root = root
        self.targets = describe.targets.map { t in
            let dir = Paths.normalize(Paths.join(root, t.path))
            return Target(
                name: t.name,
                moduleName: t.c99name ?? t.name.replacingOccurrences(of: "-", with: "_"),
                kind: Kind(describeType: t.type),
                directory: dir,
                sources: (t.sources ?? []).map { Paths.normalize(Paths.join(dir, $0)) },
                dependencies: t.target_dependencies ?? []
            )
        }
    }
}

extension PackageModel.Kind {
    init(describeType: String) {
        switch describeType {
        case "library", "regular": self = .library
        case "executable": self = .executable
        case "test": self = .test
        case "macro": self = .macro
        case "plugin": self = .plugin
        case "snippet": self = .snippet
        default: self = .other
        }
    }
}

// MARK: - Paths

enum Paths {
    static func join(_ base: String, _ relative: String) -> String {
        if relative.hasPrefix("/") { return relative }
        return base.hasSuffix("/") ? base + relative : base + "/" + relative
    }

    /// Standardises a path and resolves symlinks, so that paths from git and
    /// from SwiftPM compare equal (e.g. /tmp vs /private/tmp on macOS).
    static func normalize(_ path: String) -> String {
        var url = URL(fileURLWithPath: path).standardizedFileURL
        // Resolve symlinks for the longest existing prefix; deleted files keep their tail.
        var tail: [String] = []
        while !FileManager.default.fileExists(atPath: url.path), url.pathComponents.count > 1 {
            tail.insert(url.lastPathComponent, at: 0)
            url.deleteLastPathComponent()
        }
        url = url.resolvingSymlinksInPath()
        for component in tail { url.appendPathComponent(component) }
        var result = url.path
        while result.count > 1 && result.hasSuffix("/") { result.removeLast() }
        return result
    }

    /// True when `path` is `directory` or lies inside it.
    static func isInside(_ path: String, _ directory: String) -> Bool {
        path == directory || path.hasPrefix(directory.hasSuffix("/") ? directory : directory + "/")
    }
}
