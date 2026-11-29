import Foundation

/// Inworld returns original text tokens, including punctuation and whitespace.
struct InworldSpeechAlignment {
    struct Tokens: Decodable {
        let words: [String]
        let wordStartTimeSeconds: [Double]
        let wordEndTimeSeconds: [Double]
    }

    private let text: NSString
    private let originalOffset: Int
    private var offset = 0
    private var isAligned = true

    init(text: String, original: String) {
        self.text = text as NSString
        originalOffset = (original as NSString).range(of: text, options: .literal).location
    }

    mutating func consume(_ tokens: Tokens) -> [SpeechChunk.Word] {
        guard isAligned, originalOffset != NSNotFound else { return [] }
        var words: [SpeechChunk.Word] = []
        for (index, token) in tokens.words.enumerated() where !token.isEmpty {
            let remaining = NSRange(location: offset, length: text.length - offset)
            let range = text.range(of: token, options: [.anchored, .literal], range: remaining)
            guard range.location != NSNotFound else {
                // Don't guess which occurrence of a repeated word to highlight.
                isAligned = false
                break
            }
            offset = NSMaxRange(range)
            guard token.rangeOfCharacter(from: .alphanumerics) != nil,
                  tokens.wordStartTimeSeconds.indices.contains(index),
                  tokens.wordEndTimeSeconds.indices.contains(index) else { continue }
            let start = tokens.wordStartTimeSeconds[index]
            let end = tokens.wordEndTimeSeconds[index]
            guard start.isFinite, end.isFinite, start >= 0, end > start else { continue }
            let originalRange = NSRange(location: originalOffset + range.location, length: range.length)
            words.append(.init(range: originalRange, start: start, end: end))
        }
        return words
    }
}
