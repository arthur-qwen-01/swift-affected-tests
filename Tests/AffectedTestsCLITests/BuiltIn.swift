/// What the tool is built with, for the tests that run it. With the
/// `SyntaxScanner` trait, on by default, its default scanner is built in;
/// without it, a run that names no scanner fails, so the tests name the token
/// scanner. Item 26 of TODOs-Archive.md.
enum BuiltIn {
    #if SyntaxScanner
    /// What a run passes to choose its scanner: nothing, for the default.
    static let scannerArguments: [String] = []

    /// The ways a run can choose a scanner that is built in.
    static let scannerChoices = [[], ["--scanner", "syntax"], ["--scanner", "token"]]
    #else
    /// What a run passes to choose its scanner: the token scanner.
    static let scannerArguments = ["--scanner", "token"]

    /// The ways a run can choose a scanner that is built in.
    static let scannerChoices = [["--scanner", "token"]]
    #endif
}
