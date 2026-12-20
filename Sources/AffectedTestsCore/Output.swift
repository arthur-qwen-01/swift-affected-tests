import Foundation

extension Selection {
    public func json() throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let encoded = try encoder.encode(self)
        let decoded = try JSONSerialization.jsonObject(with: encoded)
        guard let fields = decoded as? [String: Any] else {
            throw SelectionEncodingError()
        }
        let derived: [String: Any] = [
            "filter": self.filterRegex ?? NSNull(),
            "swiftTestArguments": self.swiftTestArguments,
        ]
        let object = fields.merging(derived) { _, new in
            new
        }
        let data = try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        return String(decoding: data, as: UTF8.self)
    }

    /// Arguments to pass to `swift test`, one per element.
    /// Empty means "run everything"; `--skip .*` means "run nothing".
    public var swiftTestArguments: [String] {
        guard self.runAllReason == nil else {
            return []
        }
        guard let regex = self.filterRegex else {
            return ["--skip", ".*"]
        }
        return ["--filter", regex]
    }

    /// A regular expression for `swift test --filter`, or nil when everything
    /// (`runAllReason != nil`) or nothing (`runsNothing`) should run.
    ///
    /// Test identifiers look like `Module.Type/test()` (Swift Testing),
    /// `Module.Type/testX` (XCTest) and `Module.freeFunction()` (Swift Testing).
    public var filterRegex: String? {
        guard self.runAllReason == nil, !self.testTargets.isEmpty else {
            return nil
        }
        let alternatives = self.testTargets.flatMap(\.filterAlternatives)
        return alternatives.joined(separator: "|")
    }

    /// A human-readable explanation.
    public var explanation: String {
        let summary: String? = if let reason = self.runAllReason {
            "Run all tests: \(reason)."
        } else if self.runsNothing {
            "No tests affected."
        } else {
            nil
        }
        let dependents = self.affectedModules.filter { module in
            !self.changedModules.contains(module)
        }
        let header = [
            summary,
            Self.line("Changed modules", listing: self.changedModules),
            Self.line("Affected through dependencies", listing: dependents),
        ]
        let targets = self.testTargets.flatMap(\.explanation)
        let footer = [self.ignoredFilesLine]
        let lines = header.compactMap { $0 } + targets + footer.compactMap { $0 }
        return lines.joined(separator: "\n")
    }
}


extension Selection {
    /// "`label`: `items`", or nil when there are no items.
    static func line(_ label: String, listing items: [String]) -> String? {
        guard !items.isEmpty else {
            return nil
        }
        let list = items.joined(separator: ", ")
        return "\(label): \(list)"
    }

    /// The line that lists the ignored files, up to ten of them, or nil when
    /// there are none.
    var ignoredFilesLine: String? {
        guard !self.ignoredFiles.isEmpty else {
            return nil
        }
        let shown = self.ignoredFiles.prefix(10).joined(separator: ", ")
        let hidden = self.ignoredFiles.count - 10
        let more = hidden > 0 ? " and \(hidden) more" : ""
        return "Ignored (no target): \(shown)\(more)"
    }
}


extension Selection.TestTargetSelection {
    /// The alternatives of the filter regex that select this target's tests.
    var filterAlternatives: [String] {
        let module = NSRegularExpression.escapedPattern(for: self.moduleName)
        guard !self.all else {
            return ["^\(module)\\."]
        }
        let suites = Self.alternation(of: self.types).map { names in
            "^\(module)\\.(?:\(names))/"
        }
        let functions = Self.alternation(of: self.functions).map { names in
            "^\(module)\\.(?:\(names))\\("
        }
        return [suites, functions].compactMap { $0 }
    }

    /// The target's lines in the explanation: what runs, then why.
    var explanation: [String] {
        let calls = self.functions.map { function in
            function + "()"
        }
        let items = (self.types + calls).joined(separator: ", ")
        let runs = self.all ? "all tests" : items
        let reasons = self.reasons.map { reason in
            "  - \(reason)"
        }
        return ["\(self.target): \(runs)"] + reasons
    }
}


extension Selection.TestTargetSelection {
    /// `names` escaped for a regex and joined by `|`, or nil when there are
    /// none.
    static func alternation(of names: [String]) -> String? {
        guard !names.isEmpty else {
            return nil
        }
        let escaped = names.map(NSRegularExpression.escapedPattern(for:))
        return escaped.joined(separator: "|")
    }
}


/// Thrown when a selection does not encode as a JSON object.
public struct SelectionEncodingError: Error, CustomStringConvertible {
    public init() {}

    public var description: String {
        "a selection did not encode as a JSON object"
    }
}
