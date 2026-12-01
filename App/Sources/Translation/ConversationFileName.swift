import Foundation

/// Turns a name typed into Save As into a library file name, without `.json`.
enum ConversationFileName {
    /// Leaves room for `.json` inside the 255-byte file name limit.
    private static let maxBytes = 250

    /// Nil when nothing usable is left.
    static func clean(_ typed: String) -> String? {
        var name = String(String.UnicodeScalarView(typed.unicodeScalars.map { scalar in
            CharacterSet.controlCharacters.contains(scalar) ? " " : scalar
        }))
        name = name
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
            .trimmingCharacters(in: .whitespaces)
        if let suffix = name.range(of: ".json", options: [.anchored, .backwards, .caseInsensitive]) {
            name.removeSubrange(suffix)
        }
        // A leading dot would hide the file.
        name = String(name.drop { $0 == "." || $0.isWhitespace })
        while name.utf8.count > maxBytes {
            name.removeLast()
        }
        name = name.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? nil : name
    }
}
