import Foundation

/// The result of selecting tests for a set of changed files.
public struct Selection: Codable, Equatable {
    public struct TestTargetSelection: Codable, Equatable {
        public var target: String
        public var moduleName: String
        /// True when every test in the target must run.
        public var all: Bool
        /// Top-level types (suites / XCTestCase classes) to run, when `all` is false.
        public var types: [String]
        /// Top-level `@Test` functions to run, when `all` is false.
        public var functions: [String]
        /// Why this target was selected, one line per reason.
        public var reasons: [String]
    }

    /// Set when the whole test suite must run; the reason why.
    public var runAllReason: String?
    /// Source (non-test) targets whose code changed.
    public var changedModules: [String]
    /// Changed modules plus every target that depends on them, transitively.
    public var affectedModules: [String]
    /// Test targets with something to run, sorted by name.
    public var testTargets: [TestTargetSelection]
    /// Changed files that belong to no target and were ignored.
    public var ignoredFiles: [String]

    public var runsNothing: Bool { runAllReason == nil && testTargets.isEmpty }
}

public struct SelectorOptions {
    /// When true, a changed file that belongs to no target runs everything.
    public var runAllOnUnownedFiles = false
    /// Files (relative to the package root) whose change always runs everything.
    public var runAllFiles: [String] = ["Package.swift", "Package.resolved"]

    public init() {}
}

/// Selects test files by correlating imports with changed modules.
///
/// 1. Each changed file is mapped to the target whose directory contains it.
/// 2. Changed source targets, and all targets that depend on them, are "affected".
/// 3. A test file is selected when it imports an affected module, or when it changed itself.
/// 4. A selected file contributes its top-level types and `@Test` functions to the filter.
public struct Selector {
    public var model: PackageModel
    public var options: SelectorOptions
    /// Reads a file; injectable for tests.
    public var readFile: (String) -> SourceFacts?

    public init(model: PackageModel, options: SelectorOptions = .init(), readFile: @escaping (String) -> SourceFacts? = SourceScanner.scan(fileAt:)) {
        self.model = model.normalized()
        self.options = options
        self.readFile = readFile
    }

    /// - Parameter changedFiles: absolute paths of changed (added, modified, deleted, renamed) files.
    public func select(changedFiles: [String]) -> Selection {
        var selection = Selection(runAllReason: nil, changedModules: [], affectedModules: [], testTargets: [], ignoredFiles: [])
        let files = changedFiles.map(Paths.normalize)

        // 1. Map files to targets.
        var changedSourceTargets: Set<String> = []
        var changedTestFiles: [String: [String]] = [:]   // test target -> files
        for file in files {
            // Build output is never a source change, even when not git-ignored.
            if [".build", ".swiftpm"].contains(where: { Paths.isInside(file, Paths.join(model.root, $0)) }) { continue }
            if let runAll = options.runAllFiles.first(where: { file == Paths.normalize(Paths.join(model.root, $0)) || isVersionedManifest(file, $0) }) {
                selection.runAllReason = "\(runAll) changed"
                continue
            }
            guard let target = owningTarget(of: file) else {
                if options.runAllOnUnownedFiles && Paths.isInside(file, model.root) {
                    selection.runAllReason = selection.runAllReason ?? "\(relative(file)) belongs to no target"
                }
                selection.ignoredFiles.append(relative(file))
                continue
            }
            if target.kind == .test {
                changedTestFiles[target.name, default: []].append(file)
            } else {
                changedSourceTargets.insert(target.name)
            }
        }
        selection.changedModules = changedSourceTargets.sorted()

        // 2. Affected = changed + reverse-dependency closure.
        let affected = reverseClosure(of: changedSourceTargets)
        selection.affectedModules = affected.sorted()
        let affectedModuleNames = Set(affected.compactMap { model.target(named: $0)?.moduleName })

        if selection.runAllReason != nil { return selection }

        // 3 + 4. Walk test targets.
        for target in model.targets where target.kind == .test {
            var result = Selection.TestTargetSelection(target: target.name, moduleName: target.moduleName, all: false, types: [], functions: [], reasons: [])
            var seenTypes: Set<String> = []
            var seenFunctions: Set<String> = []

            func include(_ facts: SourceFacts, file: String, reason: String) {
                if facts.topLevelTypes.isEmpty && facts.freeTestFunctions.isEmpty {
                    result.all = true
                    result.reasons.append("\(relative(file)): \(reason); no test containers found, running the whole target")
                    return
                }
                result.reasons.append("\(relative(file)): \(reason)")
                for t in facts.topLevelTypes where seenTypes.insert(t).inserted { result.types.append(t) }
                for f in facts.freeTestFunctions where seenFunctions.insert(f).inserted { result.functions.append(f) }
            }

            // Changed files inside the test target itself.
            for file in changedTestFiles[target.name] ?? [] {
                guard file.hasSuffix(".swift") else {
                    result.all = true
                    result.reasons.append("\(relative(file)): non-Swift file changed (resource or fixture)")
                    continue
                }
                guard let facts = readFile(file) else {
                    // Deleted: its tests are gone; nothing to run for it.
                    result.reasons.append("\(relative(file)): deleted")
                    continue
                }
                if facts.declaresTests {
                    include(facts, file: file, reason: "test file changed")
                } else {
                    result.all = true
                    result.reasons.append("\(relative(file)): helper file changed")
                }
            }

            // Unchanged test files that import an affected module.
            if !affectedModuleNames.isEmpty {
                let changed = Set(changedTestFiles[target.name] ?? [])
                for file in target.sources where file.hasSuffix(".swift") && !changed.contains(file) {
                    guard let facts = readFile(file) else { continue }
                    let hits = facts.imports.intersection(affectedModuleNames).sorted()
                    guard !hits.isEmpty else { continue }
                    if facts.declaresTests {
                        include(facts, file: file, reason: "imports \(hits.joined(separator: ", "))")
                    } else {
                        // A helper importing an affected module may change behaviour of any test.
                        result.all = true
                        result.reasons.append("\(relative(file)): helper imports \(hits.joined(separator: ", "))")
                    }
                }
            }

            if result.all { result.types = []; result.functions = [] }
            if result.all || !result.types.isEmpty || !result.functions.isEmpty {
                selection.testTargets.append(result)
            }
        }
        selection.testTargets.sort { $0.target < $1.target }
        return selection
    }

    // MARK: Helpers

    func owningTarget(of file: String) -> PackageModel.Target? {
        // Explicit source membership first, then the deepest containing directory.
        if let t = model.targets.first(where: { $0.sources.contains(file) }) { return t }
        return model.targets
            .filter { Paths.isInside(file, $0.directory) }
            .max { $0.directory.count < $1.directory.count }
    }

    func reverseClosure(of changed: Set<String>) -> Set<String> {
        var dependents: [String: [String]] = [:]
        for t in model.targets {
            for d in t.dependencies { dependents[d, default: []].append(t.name) }
        }
        var result = changed
        var queue = Array(changed)
        while let next = queue.popLast() {
            for d in dependents[next] ?? [] where model.target(named: d)?.kind != .test {
                if result.insert(d).inserted { queue.append(d) }
            }
        }
        return result
    }

    func isVersionedManifest(_ file: String, _ name: String) -> Bool {
        guard name == "Package.swift" else { return false }
        let r = relative(file)
        return r.hasPrefix("Package@swift-") && r.hasSuffix(".swift") && !r.contains("/")
    }

    func relative(_ file: String) -> String {
        Paths.isInside(file, model.root) && file != model.root ? String(file.dropFirst(model.root.count + 1)) : file
    }
}
