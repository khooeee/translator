import Foundation
import NaturalLanguage

/// Sentence boundaries in recognized speech.
enum SentenceText {
    private static let terminators: Set<Character> = [".", "!", "?", "…", "。", "！", "？", "؟", "।", "۔", "።", "჻"]
    private static let closers: Set<Character> = ["\"", "'", "”", "’", "»", "」", "』", ")", "]", "）", "】"]

    /// Whether the text ends at the end of a sentence, allowing for closing
    /// quotes and brackets after the punctuation.
    private static func endsSentence(_ text: some StringProtocol) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let last = trimmed.reversed().first(where: { !closers.contains($0) }) else { return false }
        return terminators.contains(last)
    }

    /// One recognition turn can finish a sentence and start the next.
    static func splitAtLastSentence(_ text: String) -> (complete: String, remainder: String) {
        if endsSentence(text) { return (text, "") }
        let tokenizer = NLTokenizer(unit: .sentence)
        tokenizer.string = text
        let tokens = tokenizer.tokens(for: text.startIndex..<text.endIndex)
        guard let boundary = tokens.last(where: { endsSentence(text[$0]) })?.upperBound else {
            return ("", text)
        }
        return (String(text[..<boundary]), text[boundary...].trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// Joins two pieces of a sentence, with a space unless either side is in
    /// a script written without spaces between words.
    static func join(_ first: String, _ second: String) -> String {
        let first = first.trimmingCharacters(in: .whitespacesAndNewlines)
        let second = second.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let end = first.unicodeScalars.last else { return second }
        guard let start = second.unicodeScalars.first else { return first }
        let separator = writtenWithoutSpaces(end) || writtenWithoutSpaces(start) ? "" : " "
        return first + separator + second
    }

    private static func writtenWithoutSpaces(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x0E00...0x0EFF, // Thai, Lao
             0x1000...0x109F, // Myanmar
             0x1780...0x17FF, // Khmer
             0x3000...0x30FF, // CJK punctuation, Hiragana, Katakana
             0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF, // Han
             0xFF00...0xFFEF: // Full-width forms
            return true
        default:
            return false
        }
    }
}
