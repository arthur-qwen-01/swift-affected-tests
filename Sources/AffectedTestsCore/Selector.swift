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

    public var runsNothing: Bool {
        self.runAllReason == nil && self.testTargets.isEmpty
    }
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
    /// The changed files, sorted by what they belong to.
    struct Changes {
        /// Set when a changed file means every test must run; the reason why.
        var runAllReason: String?
        /// Names of the source (non-test) targets with a changed file.
        var sourceTargets: Set<String> = []
        /// The changed files of each test target, by target name.
        var testFiles: [String: [String]] = [:]
        /// Changed files that belong to no target, relative to the package root.
        var ignoredFiles: [String] = []
    }

    public var model: PackageModel
    public var options: SelectorOptions
    /// Reads a file; injectable for tests.
    public var readFile: (String) -> SourceFacts?

    /// - Parameter readFile: reads a file; `SourceScanner.scan(fileAt:)` when nil.
    public init(
        model: PackageModel,
        options: SelectorOptions = .init(),
        readFile: ((String) -> SourceFacts?)? = nil
    ) {
        self.model = model.normalized()
        self.options = options
        self.readFile = readFile ?? SourceScanner.scan(fileAt:)
    }

    /// - Parameter changedFiles: absolute paths of changed (added, modified, deleted, renamed) files.
    public func select(changedFiles: [String]) -> Selection {
        let files = changedFiles.map(Paths.normalize)
        let changes = self.classify(files)
        let affected = self.reverseClosure(of: changes.sourceTargets)
        var selection = Selection(
            runAllReason: changes.runAllReason,
            changedModules: changes.sourceTargets.sorted(),
            affectedModules: affected.sorted(),
            testTargets: [],
            ignoredFiles: changes.ignoredFiles
        )
        guard changes.runAllReason == nil else {
            return selection
        }
        let moduleNames = affected.compactMap { name in
            self.model.target(named: name)?.moduleName
        }
        let affectedModuleNames = Set(moduleNames)
        let testTargets = self.model.targets.filter { target in
            target.kind == .test
        }
        let selected = testTargets.compactMap { target in
            self.selection(
                for: target,
                changedFiles: changes.testFiles[target.name] ?? [],
                affectedModules: affectedModuleNames
            )
        }
        selection.testTargets = selected.sorted { $0.target < $1.target }
        return selection
    }

    // MARK: Changed files

    func classify(_ files: [String]) -> Changes {
        files.reduce(into: Changes()) { changes, file in
            self.classify(file, into: &changes)
        }
    }

    /// Records what one changed file belongs to: a file that runs everything,
    /// a source target, a test target or no target.
    func classify(_ file: String, into changes: inout Changes) {
        let runAllFile = self.runAllFile(matching: file)
        let target = self.owningTarget(of: file)
        let relative = self.relative(file)
        switch (runAllFile, target) {
        case _ where self.isBuildOutput(file):
            // Build output is never a source change, even when not git-ignored.
            return
        case (let runAllFile?, _):
            changes.runAllReason = "\(runAllFile) changed"
        case (nil, nil) where self.options.runAllOnUnownedFiles && Paths.isInside(file, self.model.root):
            changes.runAllReason = changes.runAllReason ?? "\(relative) belongs to no target"
            changes.ignoredFiles.append(relative)
        case (nil, nil):
            changes.ignoredFiles.append(relative)
        case (nil, let target?) where target.kind == .test:
            changes.testFiles[target.name, default: []].append(file)
        case (nil, let target?):
            changes.sourceTargets.insert(target.name)
        }
    }

    /// True for a file in `.build/` or `.swiftpm/`.
    func isBuildOutput(_ file: String) -> Bool {
        [".build", ".swiftpm"].contains { directory in
            let path = Paths.join(self.model.root, directory)
            return Paths.isInside(file, path)
        }
    }

    /// The entry of `runAllFiles` that is `file`, or nil when there is none.
    /// `Package.swift` also matches a versioned manifest such as
    /// `Package@swift-6.0.swift`.
    func runAllFile(matching file: String) -> String? {
        self.options.runAllFiles.first { name in
            let path = Paths.resolve(name, against: self.model.root)
            return file == path || self.isVersionedManifest(file, name)
        }
    }

    func owningTarget(of file: String) -> PackageModel.Target? {
        // The target that lists the file as a source, or else the one with the
        // deepest directory that contains it.
        let member = self.model.targets.first { target in
            target.sources.contains(file)
        }
        let containing = self.model.targets.filter { target in
            Paths.isInside(file, target.directory)
        }
        let deepest = containing.max { $0.directory.count < $1.directory.count }
        return member ?? deepest
    }

    func reverseClosure(of changed: Set<String>) -> Set<String> {
        let sourceTargets = self.model.targets.filter { target in
            target.kind != .test
        }
        let edges = sourceTargets.flatMap { target in
            target.dependencies.map { dependency in
                (dependency: dependency, dependent: target.name)
            }
        }
        let dependents = Dictionary(grouping: edges, by: \.dependency).mapValues { edges in
            edges.map(\.dependent)
        }
        var result = changed
        var queue = Array(changed)
        while let next = queue.popLast() {
            for dependent in dependents[next] ?? [] {
                if result.insert(dependent).inserted {
                    queue.append(dependent)
                }
            }
        }
        return result
    }

    func isVersionedManifest(_ file: String, _ name: String) -> Bool {
        let relative = self.relative(file)
        return name == "Package.swift"
            && relative.hasPrefix("Package@swift-")
            && relative.hasSuffix(".swift")
            && !relative.contains("/")
    }

    func relative(_ file: String) -> String {
        guard Paths.isInside(file, self.model.root), file != self.model.root else {
            return file
        }
        let start = self.model.root.count + 1
        return String(file.dropFirst(start))
    }

    // MARK: Test targets

    /// What to run in one test target: the tests in its changed files, and in
    /// its other files that import an affected module. Nil when nothing in it
    /// is affected.
    func selection(
        for target: PackageModel.Target,
        changedFiles: [String],
        affectedModules: Set<String>
    ) -> Selection.TestTargetSelection? {
        let changed = changedFiles.reduce(into: Selection.TestTargetSelection(target: target)) { result, file in
            self.includeChanged(file, in: &result)
        }
        let importers = target.sources.filter { file in
            !affectedModules.isEmpty && file.hasSuffix(".swift") && !changedFiles.contains(file)
        }
        let selected = importers.reduce(into: changed) { result, file in
            self.includeImporter(file, of: affectedModules, in: &result)
        }
        return selected.reported
    }

    /// Adds what a changed file in a test target runs: its own tests, or the
    /// whole target for a helper or a resource.
    func includeChanged(_ file: String, in result: inout Selection.TestTargetSelection) {
        let relative = self.relative(file)
        guard file.hasSuffix(".swift") else {
            return result.runAll(because: "\(relative): non-Swift file changed (resource or fixture)")
        }
        guard let facts = self.readFile(file) else {
            // A deleted file, whose tests are gone, so it adds nothing to run.
            return result.reasons.append("\(relative): deleted")
        }
        guard facts.declaresTests else {
            return result.runAll(because: "\(relative): helper file changed")
        }
        result.include(facts, from: relative, reason: "test file changed")
    }

    /// Adds what an unchanged test file runs when it imports an affected
    /// module: its tests, or the whole target for a helper.
    func includeImporter(_ file: String, of affectedModules: Set<String>, in result: inout Selection.TestTargetSelection) {
        guard let facts = self.readFile(file) else {
            return
        }
        let hits = facts.imports.intersection(affectedModules)
        guard !hits.isEmpty else {
            return
        }
        let modules = hits.sorted().joined(separator: ", ")
        let relative = self.relative(file)
        guard facts.declaresTests else {
            // Runs the whole target.
            // - A helper importing an affected module may change any test.
            return result.runAll(because: "\(relative): helper imports \(modules)")
        }
        result.include(facts, from: relative, reason: "imports \(modules)")
    }
}


extension Selection.TestTargetSelection {
    /// A selection of nothing in `target`.
    init(target: PackageModel.Target) {
        self.init(target: target.name, moduleName: target.moduleName, all: false, types: [], functions: [], reasons: [])
    }

    /// The selection as it is reported: nil when it runs nothing, and with no
    /// types or functions when it runs the whole target.
    var reported: Self? {
        guard self.all || !self.types.isEmpty || !self.functions.isEmpty else {
            return nil
        }
        guard self.all else {
            return self
        }
        return Self(target: self.target, moduleName: self.moduleName, all: true, types: [], functions: [], reasons: self.reasons)
    }

    /// Runs every test in the target, for `reason`.
    mutating func runAll(because reason: String) {
        self.all = true
        self.reasons.append(reason)
    }

    /// Adds the suites and free tests a file declares, for `reason`; the whole
    /// target when the scanner found none in it.
    mutating func include(_ facts: SourceFacts, from file: String, reason: String) {
        guard !facts.topLevelTypes.isEmpty || !facts.freeTestFunctions.isEmpty else {
            return self.runAll(because: "\(file): \(reason); no test containers found, running the whole target")
        }
        self.reasons.append("\(file): \(reason)")
        for type in facts.topLevelTypes where !self.types.contains(type) {
            self.types.append(type)
        }
        for function in facts.freeTestFunctions where !self.functions.contains(function) {
            self.functions.append(function)
        }
    }
}
