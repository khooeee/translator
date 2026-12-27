import Foundation

/// How far recognized text is from what was said: edits needed per character.
enum RecognitionErrorRate {
    static func between(_ reference: String, and recognized: String) -> Double {
        let reference = normalized(reference)
        guard !reference.isEmpty else { return 0 }
        return Double(editDistance(reference, normalized(recognized))) / Double(reference.count)
    }

    /// Characters that carry meaning, lowercased, so punctuation, spacing and
    /// case do not count as recognition errors.
    private static func normalized(_ text: String) -> [Character] {
        Array(text.lowercased().unicodeScalars
            .filter { CharacterSet.alphanumerics.contains($0) }
            .map(Character.init))
    }

    private static func editDistance(_ a: [Character], _ b: [Character]) -> Int {
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var previous = Array(0...b.count)
        for (i, x) in a.enumerated() {
            var current = [i + 1] + Array(repeating: 0, count: b.count)
            for (j, y) in b.enumerated() {
                current[j + 1] = min(previous[j + 1] + 1, current[j] + 1, previous[j] + (x == y ? 0 : 1))
            }
            previous = current
        }
        return previous[b.count]
    }
}
