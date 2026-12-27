import Foundation

/// Prints the problem and exits, for a run that can't start.
func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("error: \(message)\n".utf8))
    exit(2)
}
