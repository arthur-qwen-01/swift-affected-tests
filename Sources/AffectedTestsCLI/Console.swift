import Foundation

/// Where the command writes its output and errors, and reads standard input.
/// The process's own streams by default; tests pass their own.
public struct Console {
    /// - Parameters:
    ///   - write: writes a line of output; to standard output when nil.
    ///   - writeError: writes a line of errors; to standard error when nil.
    ///   - readInput: reads all of standard input when nil.
    public init(
        write: ((String) -> Void)? = nil,
        writeError: ((String) -> Void)? = nil,
        readInput: (() -> Data)? = nil
    ) {
        self.write = write ?? { line in
            print(line)
        }
        self.writeError = writeError ?? { line in
            let text = line + "\n"
            FileHandle.standardError.write(Data(text.utf8))
        }
        self.readInput = readInput ?? {
            FileHandle.standardInput.readDataToEndOfFile()
        }
    }

    /// Writes a line of output.
    public let write: (String) -> Void
    /// Writes a line of errors.
    public let writeError: (String) -> Void
    /// Reads all of standard input.
    public let readInput: () -> Data
}
