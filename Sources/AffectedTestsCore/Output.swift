import Foundation

extension Selection {
    /// A regular expression for `swift test --filter`, or nil when everything
    /// (`runAllReason != nil`) or nothing (`runsNothing`) should run.
    ///
    /// Test identifiers look like `Module.Type/test()` (Swift Testing),
    /// `Module.Type/testX` (XCTest) and `Module.freeFunction()` (Swift Testing).
    public var filterRegex: String? {
        guard runAllReason == nil, !testTargets.isEmpty else { return nil }
        var alternatives: [String] = []
        for t in testTargets {
            let module = NSRegularExpression.escapedPattern(for: t.moduleName)
            if t.all {
                alternatives.append("^\(module)\\.")
                continue
            }
            if !t.types.isEmpty {
                let names = t.types.map(NSRegularExpression.escapedPattern(for:)).joined(separator: "|")
                alternatives.append("^\(module)\\.(?:\(names))/")
            }
            if !t.functions.isEmpty {
                let names = t.functions.map(NSRegularExpression.escapedPattern(for:)).joined(separator: "|")
                alternatives.append("^\(module)\\.(?:\(names))\\(")
            }
        }
        return alternatives.joined(separator: "|")
    }

    /// Arguments to pass to `swift test`, one per element.
    /// Empty means "run everything"; `--skip .*` means "run nothing".
    public var swiftTestArguments: [String] {
        if runAllReason != nil { return [] }
        if let regex = filterRegex { return ["--filter", regex] }
        return ["--skip", ".*"]
    }

    /// A human-readable explanation.
    public var explanation: String {
        var lines: [String] = []
        if let reason = runAllReason {
            lines.append("Run all tests: \(reason).")
        } else if runsNothing {
            lines.append("No tests affected.")
        }
        if !changedModules.isEmpty { lines.append("Changed modules: \(changedModules.joined(separator: ", "))") }
        let dependents = affectedModules.filter { !changedModules.contains($0) }
        if !dependents.isEmpty { lines.append("Affected through dependencies: \(dependents.joined(separator: ", "))") }
        for t in testTargets {
            if t.all {
                lines.append("\(t.target): all tests")
            } else {
                let items = t.types + t.functions.map { $0 + "()" }
                lines.append("\(t.target): \(items.joined(separator: ", "))")
            }
            for r in t.reasons { lines.append("  - \(r)") }
        }
        if !ignoredFiles.isEmpty {
            let shown = ignoredFiles.prefix(10).joined(separator: ", ")
            let more = ignoredFiles.count > 10 ? " and \(ignoredFiles.count - 10) more" : ""
            lines.append("Ignored (no target): \(shown)\(more)")
        }
        return lines.joined(separator: "\n")
    }

    public func json() throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        var object = try JSONSerialization.jsonObject(with: encoder.encode(self)) as! [String: Any]
        object["filter"] = filterRegex ?? NSNull()
        object["swiftTestArguments"] = swiftTestArguments
        let data = try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        return String(decoding: data, as: UTF8.self)
    }
}
