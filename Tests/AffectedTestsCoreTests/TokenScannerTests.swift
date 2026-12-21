@testable import AffectedTestsCore
import Testing

@Suite struct TokenScannerTests {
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

    @Test func aRegexAfterAKeywordThatAnExpressionFollowsIsBlanked() {
        let facts = TokenScanner.scan("""
        func pattern() -> Regex<Substring> { return /{/ }
        struct After {}
        """)
        #expect(facts.topLevelTypes == ["After"])
    }

    @Test func aBackslashEscapesTheSlashAfterItInARegex() {
        let facts = TokenScanner.scan(#"""
        let pattern = /a\/{/
        struct After {}
        """#)
        #expect(facts.topLevelTypes == ["After"])
    }

    @Test func aSlashWithNoClosingSlashOnItsLineIsNoRegex() {
        let facts = TokenScanner.scan("""
        let pattern = /{
        struct Inside {}
        """)
        #expect(facts.topLevelTypes.isEmpty)
    }

    @Test func anExtendedRegexLeftOpenRunsToTheEnd() {
        let facts = TokenScanner.scan("""
        let pattern = #/ {
        struct Hidden {}
        """)
        #expect(facts.topLevelTypes.isEmpty)
    }

    @Test func anAtSignAtTheEndNamesNoAttribute() {
        let facts = TokenScanner.scan("struct Value {}\n@")
        #expect(facts.topLevelTypes == ["Value"])
        #expect(!facts.declaresTests)
    }

    @Test func xCTestCaseWithNothingBeforeItIsNoSuperclass() {
        let facts = TokenScanner.scan("XCTestCase")
        #expect(!facts.declaresTests)
    }
}
