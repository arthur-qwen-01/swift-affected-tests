@testable import AffectedTestsCore
import TestSupport
import Testing

@Suite struct SourceScannerTests {
    @Test func findsImportsIncludingAttributesAndAccessModifiers() {
        let facts = SourceScanner.scan("""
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
        let facts = SourceScanner.scan("""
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
        let facts = SourceScanner.scan(#"""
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

    @Test func helperFileIsNotATestFile() {
        let facts = SourceScanner.scan("""
        import Core
        extension User { static let fixture = User() }
        """)
        #expect(!facts.declaresTests)
        #expect(facts.topLevelTypes == ["User"])
    }

    @Test func scanFileAtReadsAFile() throws {
        let directory = try TemporaryDirectory()
        defer {
            directory.remove()
        }
        let path = try directory.write("import Core\n@Test func checks() {}\n", to: "Checks.swift")
        let expected = SourceFacts(imports: ["Core"], topLevelTypes: [], freeTestFunctions: ["checks"], declaresTests: true)
        #expect(SourceScanner.scan(fileAt: path) == expected)
    }

    @Test func scanFileAtGivesNilForAMissingFile() throws {
        let directory = try TemporaryDirectory()
        defer {
            directory.remove()
        }
        #expect(SourceScanner.scan(fileAt: directory.path(of: "Missing.swift")) == nil)
    }
}
