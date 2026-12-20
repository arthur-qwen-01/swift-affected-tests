import Foundation

/// What a lightweight, syntax-only scan of one Swift file finds.
public struct SourceFacts: Equatable {
    /// Modules named in `import` statements (including `@testable import`).
    public var imports: Set<String> = []
    /// Names of top-level types declared or extended in the file
    /// (`struct`, `class`, `enum`, `actor`, `extension`). For `extension A.B`, this is `A`.
    public var topLevelTypes: [String] = []
    /// Names of top-level functions marked `@Test` (Swift Testing free functions).
    public var freeTestFunctions: [String] = []
    /// True when the file appears to declare tests (`@Test`, `@Suite`, `XCTestCase`, `func test…`).
    public var declaresTests = false

    public init() {}
}

/// A tolerant, regex-free scanner. It does not parse Swift: it removes comments and
/// string literals, then looks at tokens and brace depth. Good enough to correlate
/// imports and top-level test containers; not a compiler.
public enum SourceScanner {
    public static func scan(_ source: String) -> SourceFacts {
        let code = stripCommentsAndStrings(source)
        var facts = SourceFacts()
        facts.imports = imports(in: code)
        scanDeclarations(code, into: &facts)
        return facts
    }

    public static func scan(fileAt path: String) -> SourceFacts? {
        guard let data = FileManager.default.contents(atPath: path) else { return nil }
        return scan(String(decoding: data, as: UTF8.self))
    }

    // MARK: Imports

    private static let importKinds: Set<String> = ["typealias", "struct", "class", "enum", "protocol", "let", "var", "func", "actor"]

    static func imports(in code: String) -> Set<String> {
        var result: Set<String> = []
        for line in code.split(separator: "\n", omittingEmptySubsequences: true) {
            var tokens = tokenize(String(line))[...]
            // Skip attributes such as @testable, @_exported, @_implementationOnly, @preconcurrency.
            while let first = tokens.first, first == "@" {
                tokens = tokens.dropFirst()
                if tokens.first.map(isIdentifier) == true { tokens = tokens.dropFirst() }
                if tokens.first == "(" {
                    while let t = tokens.first, t != ")" { tokens = tokens.dropFirst() }
                    tokens = tokens.dropFirst()
                }
            }
            // Access modifiers on imports (Swift 6): `public import Foo`, `internal import Foo`.
            while let first = tokens.first, ["public", "package", "internal", "fileprivate", "private"].contains(first) {
                tokens = tokens.dropFirst()
            }
            guard tokens.first == "import" else { continue }
            tokens = tokens.dropFirst()
            if let kind = tokens.first, importKinds.contains(kind) { tokens = tokens.dropFirst() }
            if let module = tokens.first, isIdentifier(module) { result.insert(module) }
        }
        return result
    }

    // MARK: Declarations

    private static let typeKeywords: Set<String> = ["struct", "class", "enum", "actor", "extension"]

    static func scanDeclarations(_ code: String, into facts: inout SourceFacts) {
        let tokens = tokenize(code)
        var depth = 0
        var pendingTestAttribute = false
        var seenTypes: Set<String> = []
        var seenFunctions: Set<String> = []
        var i = 0
        while i < tokens.count {
            let token = tokens[i]
            switch token {
            case "{": depth += 1
            case "}": depth = max(0, depth - 1)
            case "@":
                if i + 1 < tokens.count {
                    let attr = tokens[i + 1]
                    if attr == "Test" || attr == "Suite" { facts.declaresTests = true }
                    if attr == "Test" && depth == 0 { pendingTestAttribute = true }
                }
            case "XCTestCase":
                facts.declaresTests = true
            case "func":
                if i + 1 < tokens.count {
                    let name = tokens[i + 1]
                    if name.hasPrefix("test") { facts.declaresTests = true }
                    if depth == 0 {
                        if pendingTestAttribute, isIdentifier(name), seenFunctions.insert(name).inserted {
                            facts.freeTestFunctions.append(name)
                        }
                        pendingTestAttribute = false
                    }
                }
            default:
                if depth == 0, typeKeywords.contains(token), i + 1 < tokens.count {
                    let name = tokens[i + 1]
                    // `class func`/`class var` cannot occur at depth 0, so this is a declaration.
                    if isIdentifier(name), !typeKeywords.contains(name), seenTypes.insert(name).inserted {
                        facts.topLevelTypes.append(name)
                    }
                    pendingTestAttribute = false
                }
            }
            i += 1
        }
    }

    // MARK: Lexing helpers

    static func isIdentifier(_ s: String) -> Bool {
        guard let first = s.unicodeScalars.first else { return false }
        return first == "_" || CharacterSet.letters.contains(first) || first == "`"
    }

    /// Splits code into identifiers/keywords and single-character punctuation.
    static func tokenize(_ code: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        func flush() {
            if !current.isEmpty { tokens.append(current); current = "" }
        }
        for scalar in code.unicodeScalars {
            if scalar == "_" || CharacterSet.alphanumerics.contains(scalar) {
                current.unicodeScalars.append(scalar)
            } else if scalar == "`" {
                // Backticked identifiers: keep the name without backticks.
                continue
            } else {
                flush()
                if !CharacterSet.whitespacesAndNewlines.contains(scalar) {
                    tokens.append(String(scalar))
                }
            }
        }
        flush()
        return tokens
    }

    /// Replaces comments and string-literal contents with spaces, keeping newlines,
    /// so later passes see only code. Handles nested block comments, multi-line and
    /// raw strings, and string interpolation.
    static func stripCommentsAndStrings(_ source: String) -> String {
        let s = Array(source.unicodeScalars)
        var out = String.UnicodeScalarView()
        out.reserveCapacity(s.count)

        enum Context {
            case code(interpolationParens: Int?)   // nil: top level; n: inside \( … ) with n open parens
            case string(hashes: Int, multiline: Bool)
        }
        var stack: [Context] = [.code(interpolationParens: nil)]
        var i = 0

        func at(_ offset: Int) -> Unicode.Scalar? { i + offset < s.count ? s[i + offset] : nil }
        func blank(_ c: Unicode.Scalar) { out.append(c == "\n" ? "\n" : " ") }

        while i < s.count {
            let c = s[i]
            switch stack.last! {
            case .code(let parens):
                if c == "/" && at(1) == "/" {
                    while i < s.count && s[i] != "\n" { blank(s[i]); i += 1 }
                    continue
                }
                if c == "/" && at(1) == "*" {
                    var nesting = 0
                    repeat {
                        if s[i] == "/" && at(1) == "*" { nesting += 1; blank(s[i]); blank(s[i + 1]); i += 2; continue }
                        if s[i] == "*" && at(1) == "/" { nesting -= 1; blank(s[i]); blank(s[i + 1]); i += 2; continue }
                        blank(s[i]); i += 1
                    } while i < s.count && nesting > 0
                    continue
                }
                // String start: optional #'s then " or """.
                var hashes = 0
                while at(hashes) == "#" { hashes += 1 }
                if at(hashes) == "\"" {
                    let multiline = at(hashes + 1) == "\"" && at(hashes + 2) == "\""
                    let openLength = hashes + (multiline ? 3 : 1)
                    for _ in 0..<openLength { out.append(" ") }
                    i += openLength
                    stack.append(.string(hashes: hashes, multiline: multiline))
                    continue
                }
                if let parens {
                    if c == "(" { stack[stack.count - 1] = .code(interpolationParens: parens + 1) }
                    if c == ")" {
                        if parens == 0 { stack.removeLast(); out.append(" "); i += 1; continue }
                        stack[stack.count - 1] = .code(interpolationParens: parens - 1)
                    }
                }
                out.append(c)
                i += 1

            case .string(let hashes, let multiline):
                if c == "\\" {
                    var h = 0
                    while h < hashes && at(1 + h) == "#" { h += 1 }
                    if h == hashes {
                        if at(1 + h) == "(" {
                            for _ in 0..<(2 + h) { out.append(" ") }
                            i += 2 + h
                            stack.append(.code(interpolationParens: 0))
                            continue
                        }
                        // Escape sequence: skip the escaped character too.
                        for _ in 0..<(1 + h) { out.append(" ") }
                        i += 1 + h
                        if i < s.count { blank(s[i]); i += 1 }
                        continue
                    }
                }
                if c == "\"" {
                    let quoteLength = multiline ? 3 : 1
                    var closes = true
                    for k in 0..<quoteLength where at(k) != "\"" { closes = false }
                    for k in 0..<hashes where at(quoteLength + k) != "#" { closes = false }
                    if closes {
                        for _ in 0..<(quoteLength + hashes) { out.append(" ") }
                        i += quoteLength + hashes
                        stack.removeLast()
                        continue
                    }
                }
                // An unterminated single-line string ends at the newline.
                if c == "\n" && !multiline { stack.removeLast() }
                blank(c)
                i += 1
            }
        }
        return String(out)
    }
}
