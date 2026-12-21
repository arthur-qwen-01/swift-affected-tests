import Foundation

/// A tolerant scanner that reads tokens, with no parser and no regular
/// expressions. It blanks comments and string literals, then looks at the
/// tokens and the brace depth. Good enough to correlate imports and top-level
/// test containers; not a compiler.
public struct TokenScanner: SourceScanning, Sendable {
    /// A file's tokens, line by line, with its comments and string literals
    /// blanked.
    public struct Tokens: Sendable {
        init(lines: [[String]]) {
            self.lines = lines
        }

        public let lines: [[String]]
    }

    public init() {}

    public static func parse(_ source: String) -> Tokens {
        let code = Self.stripCommentsAndStrings(source)
        let lines = code.split(separator: "\n", omittingEmptySubsequences: false).map { line in
            Self.tokenize(String(line))
        }
        return Tokens(lines: lines)
    }

    public static func imports(in source: Tokens) -> Set<String> {
        let modules = source.lines.compactMap(Self.importedModule(inTokens:))
        return Set(modules)
    }

    public static func testDeclarations(in source: Tokens) -> TestDeclarations {
        let tokens = Array(source.lines.joined())
        return Self.testDeclarations(inTokens: tokens)
    }

    // MARK: Declarations

    /// The top-level types and the tests that tokens declare.
    static func testDeclarations(inTokens tokens: [String]) -> TestDeclarations {
        var topLevelTypes: [String] = []
        var freeTestFunctions: [String] = []
        var declaresTests = false
        var depth = 0
        var pendingTestAttribute = false
        for index in tokens.indices {
            let token = tokens[index]
            let previous = Self.token(at: index - 1, in: tokens)
            let next = Self.token(at: index + 1, in: tokens)
            let attribute = Self.attributeName(at: index, in: tokens)
            switch token {
            case "{":
                depth += 1
            case "}":
                depth = max(0, depth - 1)
            case "@" where attribute == "Test" && depth == 0:
                declaresTests = true
                pendingTestAttribute = true
            case "@" where attribute == "Test" || attribute == "Suite":
                declaresTests = true
            case "XCTestCase" where Self.isInheritedOrExtended(at: index, in: tokens):
                declaresTests = true
            case "func" where depth == 0 && pendingTestAttribute:
                // A free function marked `@Test`.
                Self.appendNew(next, to: &freeTestFunctions)
                pendingTestAttribute = false
            case "func" where next.hasPrefix("test"):
                declaresTests = true
            case _ where previous == ".":
                // A member's name, which may spell a keyword, as in
                // `Kind.class`.
                break
            case _ where depth == 0 && Self.typeKeywords.contains(token) && !Self.typeKeywords.contains(next):
                // A top-level type or extension.
                // - `class func` and `class var` can't occur at depth 0.
                Self.appendNew(next, to: &topLevelTypes)
                pendingTestAttribute = false
            case _ where depth == 0 && Self.typeKeywords.contains(token):
                // Two type keywords in a row, which name no type.
                pendingTestAttribute = false
            default:
                break
            }
        }
        return TestDeclarations(
            topLevelTypes: topLevelTypes,
            freeTestFunctions: freeTestFunctions,
            declaresTests: declaresTests
        )
    }

    /// The token at `index`, or an empty string past either end.
    static func token(at index: Int, in tokens: [String]) -> String {
        tokens.indices.contains(index) ? tokens[index] : ""
    }

    /// The name of the attribute that the `@` at `index` starts, the last
    /// component of a qualified one: `Test` for `@Test` and for
    /// `@Testing.Test`. Nil when the token there is no `@`.
    static func attributeName(at index: Int, in tokens: [String]) -> String? {
        guard tokens[index] == "@" else {
            return nil
        }
        return Self.lastName(in: tokens[(index + 1)...])
    }

    /// The last component of the qualified name that tokens start with:
    /// `B` for `A . B`, and `A` for `A` alone. Nil for no tokens.
    static func lastName(in tokens: ArraySlice<String>) -> String? {
        guard let first = tokens.first else {
            return nil
        }
        let rest = tokens.dropFirst()
        guard rest.first == ".", rest.count > 1 else {
            return first
        }
        return Self.lastName(in: rest.dropFirst())
    }

    /// True when the type named at `index` is in a type's inheritance list or
    /// is the type an extension extends, as `XCTestCase` is in
    /// `class LegacyTests: XCTestCase` and in `extension XCTestCase`: going
    /// back from it over names and the punctuation of a list of types reaches
    /// a keyword that declares a type first.
    static func isInheritedOrExtended(at index: Int, in tokens: [String]) -> Bool {
        let before = tokens[..<index].reversed()
        let declaration = before.first { token in
            !Self.isInTypeList(token)
        }
        return declaration.map(Self.inheritingKeywords.contains) ?? false
    }

    /// True for a token that a list of types can hold: a name that is no
    /// keyword these lists stop at, or `.`, `,`, `:`, `<`, `>` and `&`.
    static func isInTypeList(_ token: String) -> Bool {
        let stops = Self.inheritingKeywords.union(Self.nonInheritingKeywords)
        let isName = Self.isIdentifier(token) && !stops.contains(token)
        return isName || Self.typeListPunctuation.contains(token)
    }

    /// Appends `name` to `names` when it is an identifier not yet there.
    static func appendNew(_ name: String, to names: inout [String]) {
        guard Self.isIdentifier(name), !names.contains(name) else {
            return
        }
        names.append(name)
    }

    // MARK: Imports

    /// The module an `import` in a line's tokens names, or nil when the line
    /// imports nothing. For `import struct Models.User`, this is `Models`.
    static func importedModule(inTokens tokens: [String]) -> String? {
        let statement = Self.droppingAttributesAndModifiers(ArraySlice(tokens))
        guard statement.first == "import" else {
            return nil
        }
        let path = Self.droppingImportKind(statement.dropFirst())
        guard let module = path.first, Self.isIdentifier(module) else {
            return nil
        }
        return module
    }

    /// The tokens after any leading attributes, such as `@testable`,
    /// `@_spi(Internal)` and `@preconcurrency`, and access modifiers, such as
    /// the `public` of Swift 6's `public import Foo`.
    static func droppingAttributesAndModifiers(_ tokens: ArraySlice<String>) -> ArraySlice<String> {
        var rest = tokens
        while rest.first == "@" {
            rest = Self.droppingAttribute(rest)
        }
        while let first = rest.first, Self.accessModifiers.contains(first) {
            rest = rest.dropFirst()
        }
        return rest
    }

    /// The tokens after the attribute they start with: its `@`, its name and
    /// any arguments in parentheses.
    static func droppingAttribute(_ tokens: ArraySlice<String>) -> ArraySlice<String> {
        let afterAt = tokens.dropFirst()
        let hasName = afterAt.first.map(Self.isIdentifier) ?? false
        let afterName = hasName ? afterAt.dropFirst() : afterAt
        guard afterName.first == "(" else {
            return afterName
        }
        let closing = afterName.drop { token in
            token != ")"
        }
        return closing.dropFirst()
    }

    /// The tokens after the kind of a single-declaration import, such as the
    /// `struct` of `import struct Models.User`.
    static func droppingImportKind(_ tokens: ArraySlice<String>) -> ArraySlice<String> {
        guard let first = tokens.first, Self.importKinds.contains(first) else {
            return tokens
        }
        return tokens.dropFirst()
    }

    // MARK: Lexing helpers

    static func isIdentifier(_ s: String) -> Bool {
        guard let first = s.unicodeScalars.first else {
            return false
        }
        return first == "_" || CharacterSet.letters.contains(first) || first == "`"
    }

    /// Splits code into identifiers/keywords and single-character punctuation.
    static func tokenize(_ code: String) -> [String] {
        var tokens: [String] = []
        var current = ""

        func flush() {
            guard !current.isEmpty else {
                return
            }
            tokens.append(current)
            current = ""
        }

        for scalar in code.unicodeScalars {
            switch scalar {
            case "`":
                // Drops the backticks of a backticked identifier, keeping its
                // name.
                break
            case _ where scalar == "_" || CharacterSet.alphanumerics.contains(scalar):
                current.unicodeScalars.append(scalar)
            case _ where CharacterSet.whitespacesAndNewlines.contains(scalar):
                flush()
            default:
                flush()
                tokens.append(String(scalar))
            }
        }
        flush()
        return tokens
    }

    /// Replaces comments, string-literal contents and regex literals with
    /// spaces, keeping newlines, so later passes see only code. Handles nested
    /// block comments, multi-line and raw strings, string interpolation, and
    /// regex literals bare (`/…/`) and extended (`#/…/#`).
    static func stripCommentsAndStrings(_ source: String) -> String {
        let s = Array(source.unicodeScalars)
        var out = String.UnicodeScalarView()
        out.reserveCapacity(s.count)

        enum Context {
            // nil: top level; n: inside \( … ) with n open parentheses.
            case code(interpolationParens: Int?)
            case string(hashes: Int, multiline: Bool)
        }
        var stack: [Context] = [.code(interpolationParens: nil)]
        var i = 0

        func at(_ offset: Int) -> Unicode.Scalar? {
            i + offset < s.count ? s[i + offset] : nil
        }

        func blanked(_ c: Unicode.Scalar) -> Unicode.Scalar {
            c == "\n" ? "\n" : " "
        }

        // Copies the next scalar unchanged and moves past it.
        func keep() {
            out.append(s[i])
            i += 1
        }

        // Blanks the next `count` scalars, or as many as are left, and moves
        // past them.
        func skip(_ count: Int) {
            let end = min(i + count, s.count)
            let blanks = s[i..<end].map(blanked)
            out.append(contentsOf: blanks)
            i = end
        }

        // Blanks a line comment, up to its newline.
        func skipLineComment() {
            let end = s[i...].firstIndex(of: "\n") ?? s.count
            skip(end - i)
        }

        // Blanks a block comment, which may nest.
        func skipBlockComment() {
            var nesting = 0
            repeat {
                switch (s[i], at(1)) {
                case ("/", "*"?):
                    nesting += 1
                    skip(2)
                case ("*", "/"?):
                    nesting -= 1
                    skip(2)
                default:
                    skip(1)
                }
            } while i < s.count && nesting > 0
        }

        // The delimiter of a string literal that starts here, or nil when
        // none does: its number of `#`s, and whether it is multiline.
        func stringOpening() -> (hashes: Int, multiline: Bool)? {
            let hashes = s[i...].prefix { c in c == "#" }.count
            guard at(hashes) == "\"" else {
                return nil
            }
            let multiline = at(hashes + 1) == "\"" && at(hashes + 2) == "\""
            return (hashes, multiline)
        }

        // True when the scalars here start with `delimiter`.
        func startsWith(_ delimiter: [Unicode.Scalar]) -> Bool {
            s[i...].starts(with: delimiter)
        }

        // True when a bare regex literal can start at the `/` here, as Swift
        // reads one (SE-0354): not before a space or a tab, and where an
        // expression starts, so not after an operand, which a name, a number
        // or a closing bracket ends, unless that name is a keyword that an
        // expression follows, such as `return`.
        func bareRegexCanStart() -> Bool {
            guard at(1) != " ", at(1) != "\t" else {
                return false
            }
            let before = out.reversed().drop { c in
                CharacterSet.whitespacesAndNewlines.contains(c)
            }
            guard let last = before.first else {
                return true
            }
            let word = String(String.UnicodeScalarView(before.prefix(while: Self.isNameScalar).reversed()))
            guard word.isEmpty else {
                return Self.keywordsBeforeAnExpression.contains(word)
            }
            return !Self.operandEnds.contains(last)
        }

        // The length of a regex literal that starts here, or nil when none
        // does: `#/…/#`, with as many `#`s at both ends, which may span lines,
        // or a bare `/…/` on one line. A backslash escapes the scalar after it.
        func regexLength() -> Int? {
            let hashes = s[i...].prefix { c in c == "#" }.count
            guard at(hashes) == "/", hashes > 0 || bareRegexCanStart() else {
                return nil
            }
            let closing = [Unicode.Scalar("/")] + Array(repeating: Unicode.Scalar("#"), count: hashes)
            var j = i + hashes + 1
            while j < s.count {
                switch s[j] {
                case "\n" where hashes == 0:
                    return nil
                case "/" where s[j...].starts(with: closing):
                    return j + closing.count - i
                case "\\":
                    j += 2
                default:
                    j += 1
                }
            }
            return nil
        }

        // One step in code: a comment, the start of a string, a regex
        // literal, the end of an interpolation, or a scalar kept as it is.
        func stepInCode(interpolationParens parens: Int?) {
            switch (s[i], at(1), stringOpening(), regexLength(), parens) {
            case ("/", "/"?, _, _, _):
                skipLineComment()
            case ("/", "*"?, _, _, _):
                skipBlockComment()
            case (_, _, _, let length?, _):
                skip(length)
            case (_, _, let opening?, _, _):
                let quotes = opening.multiline ? 3 : 1
                skip(opening.hashes + quotes)
                stack.append(.string(hashes: opening.hashes, multiline: opening.multiline))
            case ("(", _, _, _, let parens?):
                stack[stack.count - 1] = .code(interpolationParens: parens + 1)
                keep()
            case (")", _, _, _, 0?):
                // Closes the interpolation, back in its string.
                stack.removeLast()
                skip(1)
            case (")", _, _, _, let parens?):
                stack[stack.count - 1] = .code(interpolationParens: parens - 1)
                keep()
            default:
                keep()
            }
        }

        // One step in a string: an interpolation, an escape sequence, the end
        // of the string, or a scalar blanked.
        func stepInString(hashes: Int, multiline: Bool) {
            let hashMarks = Array(repeating: Unicode.Scalar("#"), count: hashes)
            let quotes = Array(repeating: Unicode.Scalar("\""), count: multiline ? 3 : 1)
            let escape = startsWith(["\\"] + hashMarks)
            switch s[i] {
            case "\\" where escape && at(1 + hashes) == "(":
                // Opens an interpolation, which is code up to its closing
                // parenthesis.
                skip(2 + hashes)
                stack.append(.code(interpolationParens: 0))
            case "\\" where escape:
                // An escape sequence, blanked with the character it escapes.
                skip(2 + hashes)
            case "\"" where startsWith(quotes + hashMarks):
                skip(quotes.count + hashes)
                stack.removeLast()
            case "\n" where !multiline:
                // Ends a single-line string left open at the end of its line.
                stack.removeLast()
                skip(1)
            default:
                skip(1)
            }
        }

        while i < s.count, let context = stack.last {
            switch context {
            case .code(let parens):
                stepInCode(interpolationParens: parens)
            case .string(let hashes, let multiline):
                stepInString(hashes: hashes, multiline: multiline)
            }
        }
        return String(out)
    }

    // MARK: Keywords

    /// True for a scalar that a name or a number is made of.
    private static func isNameScalar(_ c: Unicode.Scalar) -> Bool {
        c == "_" || CharacterSet.alphanumerics.contains(c)
    }

    /// Keywords after which an expression starts, so that a `/` after them
    /// starts a regex literal.
    private static let keywordsBeforeAnExpression: Set<String> = [
        "return", "case", "in", "where", "if", "guard", "while", "else", "throw", "try", "await", "switch",
    ]

    /// Scalars that end an operand, after which a `/` divides.
    private static let operandEnds: Set<Unicode.Scalar> = [")", "]", "}", "`"]

    private static let importKinds: Set<String> = ["typealias", "struct", "class", "enum", "protocol", "let", "var", "func", "actor"]

    private static let accessModifiers: Set<String> = ["public", "package", "internal", "fileprivate", "private"]

    private static let typeKeywords: Set<String> = ["struct", "class", "enum", "actor", "extension"]

    /// The keywords whose declaration may inherit from a type, or extend it.
    private static let inheritingKeywords: Set<String> = Self.typeKeywords.union(["protocol"])

    /// Keywords before which a list of types never goes back, as the `let`
    /// of `let XCTestCase = 1` and the `where` of `where Self: XCTestCase`.
    private static let nonInheritingKeywords: Set<String> = [
        "let", "var", "func", "init", "subscript", "case", "where", "typealias", "return", "in",
    ]

    private static let typeListPunctuation: Set<String> = [".", ",", ":", "<", ">", "&"]
}

