import Foundation

/// Incrementally splits the model's reply into the language code (line 1) and
/// the translation (the rest), so translated text can be shown as it streams.
/// A reply without a language line is treated as translation only.
struct TranslationReplyParser {
    private(set) var language: String?
    private(set) var translation = ""

    private var buffer = ""
    private var headerDone = false
    private var pendingWhitespace = ""
    /// A trailing backslash held back until the next chunk shows what it escapes.
    private var heldBackslash = false

    private static let maxLanguageLineLength = 16

    /// Returns the translation text that became available with this chunk.
    mutating func push(_ chunk: String) -> String {
        guard !chunk.isEmpty else { return "" }
        if headerDone { return emit(chunk) }

        buffer += chunk
        buffer = String(buffer.drop(while: \.isWhitespace))
        guard let newline = buffer.firstIndex(where: \.isNewline) else {
            // Still inside line 1. Keep buffering while it could be a language code.
            if buffer.count <= Self.maxLanguageLineLength { return "" }
            return finishHeader(firstLine: "", rest: buffer)
        }
        return finishHeader(firstLine: String(buffer[..<newline]), rest: String(buffer[buffer.index(after: newline)...]))
    }

    /// Call once the stream ends, to flush a reply that never reached a newline.
    mutating func end() -> String {
        var out = ""
        if !headerDone {
            if let code = Self.languageCode(in: buffer) {
                headerDone = true
                language = code
            } else {
                out = finishHeader(firstLine: "", rest: buffer)
            }
        }
        if heldBackslash {
            heldBackslash = false
            translation += "\\"
            out += "\\"
        }
        return out
    }

    private mutating func finishHeader(firstLine: String, rest: String) -> String {
        headerDone = true
        buffer = ""
        if let code = Self.languageCode(in: firstLine) {
            language = code
            return emit(rest)
        }
        return emit(firstLine.isEmpty ? rest : firstLine + "\n" + rest)
    }

    /// Trims leading whitespace and holds back trailing whitespace until more
    /// text follows, so the emitted pieces concatenate to a trimmed translation.
    /// Quotes the model escaped as \" or \' are emitted unescaped.
    private mutating func emit(_ text: String) -> String {
        var out = (heldBackslash ? "\\" : "") + pendingWhitespace + text
        heldBackslash = false
        pendingWhitespace = ""
        if translation.isEmpty {
            out = String(out.drop(while: \.isWhitespace))
        }
        out = Self.unescapingQuotes(out)
        let trailing = out.reversed().prefix(while: \.isWhitespace).count
        if trailing > 0 {
            pendingWhitespace = String(out.suffix(trailing))
            out = String(out.dropLast(trailing))
        }
        if out.last == "\\" {
            heldBackslash = true
            out.removeLast()
        }
        translation += out
        return out
    }

    /// Replaces \' and \" with the quote itself. A backslash before any other
    /// character is kept, and one at the end is the caller's to hold back.
    private static func unescapingQuotes(_ text: String) -> String {
        guard text.contains("\\") else { return text }
        var out = ""
        out.reserveCapacity(text.count)
        var index = text.startIndex
        while index < text.endIndex {
            let next = text.index(after: index)
            if text[index] == "\\", next < text.endIndex {
                switch text[next] {
                case "\"", "'":
                    out.append(text[next])
                    index = text.index(after: next)
                    continue
                default:
                    break
                }
            }
            out.append(text[index])
            index = next
        }
        return out
    }

    /// A line holding only a language tag such as "es", "yue" or "pt-BR".
    private static func languageCode(in line: String) -> String? {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmed.split(separator: "-", omittingEmptySubsequences: false)
        guard
            let primary = parts.first, parts.count <= 2,
            (2...3).contains(primary.count),
            primary.allSatisfy({ $0.isASCII && $0.isLetter }),
            parts.dropFirst().allSatisfy({ (2...8).contains($0.count) && $0.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) } })
        else { return nil }
        return primary.lowercased()
    }
}
