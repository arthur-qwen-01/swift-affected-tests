import Foundation

/// Where the command writes its output and errors, and reads its input: the
/// process's own streams by default; tests pass handles of their own.
public struct Console: Sendable {
    /// - Parameters:
    ///   - output: standard output when nil.
    ///   - error: standard error when nil.
    ///   - input: standard input when nil.
    public init(output: FileHandle? = nil, error: FileHandle? = nil, input: FileHandle? = nil) {
        self.output = output ?? .standardOutput
        self.error = error ?? .standardError
        self.input = input ?? .standardInput
    }

    /// Writes `line` and a newline to the output.
    public func write(_ line: String) {
        let text = line + "\n"
        self.output.write(Data(text.utf8))
    }

    /// Writes `line` and a newline to the errors.
    public func writeError(_ line: String) {
        let text = line + "\n"
        self.error.write(Data(text.utf8))
    }

    /// Everything left in the input.
    public func readInput() -> Data {
        self.input.readDataToEndOfFile()
    }

    public let output: FileHandle
    public let error: FileHandle
    public let input: FileHandle
}
