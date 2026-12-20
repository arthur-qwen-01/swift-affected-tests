@testable import AffectedTestsCore
import TestSupport
import Testing

@Suite struct TokenScannerTests {
    @Test func findsImportsIncludingAttributesAndAccessModifiers() {
        let facts = TokenScanner.scan("""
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

    @Test func findsTopLevelTypesAndFreeTests() {
        let facts = TokenScanner.scan("""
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

    @Test func ignoresBracesInStringsAndComments() {
        let facts = TokenScanner.scan(#"""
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

    @Test func anImportOfSomethingThatIsNotAModuleNameImportsNothing() {
        let facts = TokenScanner.scan("""
        import 42
        import
        import Core
        """)
        #expect(facts.imports == ["Core"])
    }

    @Test func aLoneAtSignIsNoAttribute() {
        let facts = TokenScanner.scan("""
        @
        import Core
        """)
        #expect(facts.imports == ["Core"])
    }

    @Test func aLineCommentAtTheEndOfTheFileIsStripped() {
        let facts = TokenScanner.scan("import Core\n// import Hidden")
        #expect(facts.imports == ["Core"])
    }

    @Test func backticksAroundANameAreDropped() {
        let facts = TokenScanner.scan("""
        import `Core`
        struct `Default` {}
        @Test func `free`() {}
        """)
        #expect(facts.imports == ["Core"])
        #expect(facts.topLevelTypes == ["Default"])
        #expect(facts.freeTestFunctions == ["free"])
    }

    @Test func twoTypeKeywordsInARowNameNoType() {
        let facts = TokenScanner.scan("""
        class struct Pair {}
        """)
        #expect(facts.topLevelTypes == ["Pair"])
    }

    @Test func aTypeKeywordAtTheEndNamesNoType() {
        let facts = TokenScanner.scan("struct")
        #expect(facts.topLevelTypes.isEmpty)
    }

    @Test func anEscapedQuoteDoesNotEndAString() {
        let facts = TokenScanner.scan(#"""
        let a = "quote \" { brace"
        struct After {}
        """#)
        #expect(facts.topLevelTypes == ["After"])
    }

    @Test func aStringLeftOpenEndsWithItsLine() {
        let facts = TokenScanner.scan("""
        let a = "open {
        struct After {}
        """)
        #expect(facts.topLevelTypes == ["After"])
    }

    @Test func helperFileIsNotATestFile() {
        let facts = TokenScanner.scan("""
        import Core
        extension User { static let fixture = User() }
        """)
        #expect(!facts.declaresTests)
        #expect(facts.topLevelTypes == ["User"])
    }

    @Test func aTokenScannerIsAValueOfItsType() {
        let scanner = TokenScanner()
        let facts = type(of: scanner).scan("import Core\n@Test func checks() {}\n")
        #expect(facts.imports == ["Core"])
        #expect(facts.freeTestFunctions == ["checks"])
    }

    @Test func parseBlanksCommentsAndStringsAndKeepsTheLines() {
        let parsed = TokenScanner.parse("""
        import Core // and more
        let s = "a { b"

        struct S {}
        """)
        #expect(parsed.lines == [["import", "Core"], ["let", "s", "="], [], ["struct", "S", "{", "}"]])
    }

    @Test func importsAndTestDeclarationsReadOneParse() {
        let parsed = TokenScanner.parse("""
        import Testing
        @testable import Core
        @Suite struct CoreTests {}
        @Test func free() {}
        """)
        let declarations = TestDeclarations(topLevelTypes: ["CoreTests"], freeTestFunctions: ["free"], declaresTests: true)
        #expect(TokenScanner.imports(in: parsed) == ["Testing", "Core"])
        #expect(TokenScanner.testDeclarations(in: parsed) == declarations)
    }

    @Test func scanFileAtReadsASwiftFile() throws {
        let directory = try TemporaryDirectory()
        defer {
            directory.remove()
        }
        let path = try directory.write("import Core\n@Test func checks() {}\n", to: "Checks.swift")
        let expected = SourceFacts(imports: ["Core"], topLevelTypes: [], freeTestFunctions: ["checks"], declaresTests: true)
        #expect(TokenScanner.scan(fileAt: path) == expected)
    }
}
