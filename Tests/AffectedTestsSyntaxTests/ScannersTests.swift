import AffectedTestsCore
import AffectedTestsSyntax
import TestSupport
import Testing

/// What every scanner finds, checked for each of them.
@Suite struct ScannersTests {
    @Test(arguments: Scanner.allCases)
    func findsImportsIncludingAttributesAndAccessModifiers(scanner: Scanner) {
        let facts = scanner.scan("""
        import Testing
        @testable import Core
        @_spi(Internal) @testable import Feature
        public import Networking
        import struct Models.User
        @preconcurrency import Dispatch
        // import Commented
        let s = "import InString"
        """)
        #expect(facts.imports == ["Testing", "Core", "Feature", "Networking", "Models", "Dispatch"])
    }

    @Test(arguments: Scanner.allCases)
    func findsTopLevelTypesAndFreeTests(scanner: Scanner) {
        let facts = scanner.scan("""
        import Testing
        @Suite("Adding") struct AddTests {
            struct Nested { @Test func inner() {} }
            @Test func adds() {}
        }
        extension AddTests { @Test func more() {} }
        extension Outer.Inner {}
        final class LegacyTests: XCTestCase { func testX() {} }
        @Test("free", arguments: [1, 2]) func freeTest(x: Int) {}
        func helper() {}
        @MainActor @Test func onMain() {}
        """)
        #expect(facts.topLevelTypes == ["AddTests", "Outer", "LegacyTests"])
        #expect(facts.freeTestFunctions == ["freeTest", "onMain"])
        #expect(facts.declaresTests)
    }

    @Test(arguments: Scanner.allCases)
    func ignoresBracesInStringsAndComments(scanner: Scanner) {
        let facts = scanner.scan(#"""
        /* { nested /* } */ { */
        let a = "}"
        let b = #"raw " } "#
        let c = """
            { multi } "
            """
        let d = "\(foo("}")) {"
        struct AfterStrings {}
        """#)
        #expect(facts.topLevelTypes == ["AfterStrings"])
    }

    @Test(arguments: Scanner.allCases)
    func anImportOfSomethingThatIsNotAModuleNameImportsNothing(scanner: Scanner) {
        let facts = scanner.scan("""
        import 42
        import
        import Core
        """)
        #expect(facts.imports == ["Core"])
    }

    @Test(arguments: Scanner.allCases)
    func aLoneAtSignIsNoAttribute(scanner: Scanner) {
        let facts = scanner.scan("""
        @
        import Core
        """)
        #expect(facts.imports == ["Core"])
    }

    @Test(arguments: Scanner.allCases)
    func aLineCommentAtTheEndOfTheFileIsStripped(scanner: Scanner) {
        let facts = scanner.scan("import Core\n// import Hidden")
        #expect(facts.imports == ["Core"])
    }

    @Test(arguments: Scanner.allCases)
    func backticksAroundANameAreDropped(scanner: Scanner) {
        let facts = scanner.scan("""
        import `Core`
        struct `Default` {}
        @Test func `free`() {}
        """)
        #expect(facts.imports == ["Core"])
        #expect(facts.topLevelTypes == ["Default"])
        #expect(facts.freeTestFunctions == ["free"])
    }

    @Test(arguments: Scanner.allCases)
    func twoTypeKeywordsInARowNameNoType(scanner: Scanner) {
        let facts = scanner.scan("""
        class struct Pair {}
        """)
        #expect(facts.topLevelTypes == ["Pair"])
    }

    @Test(arguments: Scanner.allCases)
    func aTypeKeywordAtTheEndNamesNoType(scanner: Scanner) {
        let facts = scanner.scan("struct")
        #expect(facts.topLevelTypes.isEmpty)
    }

    @Test(arguments: Scanner.allCases)
    func anEscapedQuoteDoesNotEndAString(scanner: Scanner) {
        let facts = scanner.scan(#"""
        let a = "quote \" { brace"
        struct After {}
        """#)
        #expect(facts.topLevelTypes == ["After"])
    }

    @Test(arguments: Scanner.allCases)
    func aStringLeftOpenEndsWithItsLine(scanner: Scanner) {
        let facts = scanner.scan("""
        let a = "open {
        struct After {}
        """)
        #expect(facts.topLevelTypes == ["After"])
    }

    @Test(arguments: Scanner.allCases)
    func helperFileIsNotATestFile(scanner: Scanner) {
        let facts = scanner.scan("""
        import Core
        extension User { static let fixture = User() }
        """)
        #expect(!facts.declaresTests)
        #expect(facts.topLevelTypes == ["User"])
    }

    @Test(arguments: Scanner.allCases)
    func scanFileAtReadsASwiftFile(scanner: Scanner) throws {
        let directory = try TemporaryDirectory()
        defer {
            directory.remove()
        }
        let path = try directory.write("import Core\n@Test func checks() {}\n", to: "Checks.swift")
        let expected = SourceFacts(imports: ["Core"], topLevelTypes: [], freeTestFunctions: ["checks"], declaresTests: true)
        #expect(scanner.scan(fileAt: path) == expected)
    }

    // MARK: Where the scanners differ

    @Test(arguments: Scanner.allCases)
    func aBraceInARegexLiteralHidesWhatFollowsFromTheTokenScanner(scanner: Scanner) {
        let facts = scanner.scan("""
        let pattern = /{/
        struct After {}
        """)
        let expected: [String] = switch scanner {
        case .token:
            []
        case .syntax:
            ["After"]
        }
        #expect(facts.topLevelTypes == expected)
    }

    @Test(arguments: Scanner.allCases)
    func aKeywordAsAMemberNameIsATypeToTheTokenScanner(scanner: Scanner) {
        let facts = scanner.scan("""
        let kind = Kind.class
        let count = 1
        """)
        let expected: [String] = switch scanner {
        case .token:
            ["let"]
        case .syntax:
            []
        }
        #expect(facts.topLevelTypes == expected)
    }

    @Test(arguments: Scanner.allCases)
    func aQualifiedTestAttributeIsATestOnlyToTheSyntaxScanner(scanner: Scanner) {
        let facts = scanner.scan("@Testing.Test func qualified() {}")
        let expected: [String] = switch scanner {
        case .token:
            []
        case .syntax:
            ["qualified"]
        }
        #expect(facts.freeTestFunctions == expected)
        #expect(facts.declaresTests == (scanner == .syntax))
    }

    @Test(arguments: Scanner.allCases)
    func anyXCTestCaseIsATestToTheTokenScanner(scanner: Scanner) {
        let facts = scanner.scan("let XCTestCase = 1")
        #expect(facts.declaresTests == (scanner == .token))
    }
}


/// The scanners the expectations are checked for.
enum Scanner: String, CaseIterable, Sendable {
    case token
    case syntax

    /// The facts of `source`, as the scanner finds them.
    func scan(_ source: String) -> SourceFacts {
        switch self {
        case .token:
            TokenScanner.scan(source)
        case .syntax:
            SyntaxScanner.scan(source)
        }
    }

    /// The facts of the file at `path`, as the scanner finds them.
    func scan(fileAt path: String) -> SourceFacts? {
        switch self {
        case .token:
            TokenScanner.scan(fileAt: path)
        case .syntax:
            SyntaxScanner.scan(fileAt: path)
        }
    }
}
