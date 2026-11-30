import Foundation
import TranslatorCore

/// A saved conversation or speech: the caption archive plus when it was saved and which mode it used.
struct ConversationDocument: Sendable {
    var archive: ConversationArchive
    var mode: ListeningMode?
    var savedAt: Date?

    init(phrases: [Phrase], mode: ListeningMode, savedAt: Date) {
        self.init(archive: ConversationArchive(phrases: phrases), mode: mode, savedAt: savedAt)
    }

    init(archive: ConversationArchive, mode: ListeningMode?, savedAt: Date?) {
        self.archive = archive
        self.mode = mode
        self.savedAt = savedAt
    }

    /// `savedAt` and `mode` are optional so a file written by an older build still opens.
    init(data: Data, maxPhrases: Int) throws {
        archive = try ConversationArchive(data: data, maxPhrases: maxPhrases)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw CocoaError(.coderInvalidValue)
        }
        switch json["mode"] {
        case nil:
            mode = nil
        case let name as String:
            guard let mode = ListeningMode(rawValue: name) else { throw CocoaError(.coderInvalidValue) }
            self.mode = mode
        default:
            throw CocoaError(.coderInvalidValue)
        }
        switch json["savedAt"] {
        case nil:
            savedAt = nil
        case let text as String:
            guard let date = Self.date(from: text) else { throw CocoaError(.coderInvalidValue) }
            savedAt = date
        default:
            throw CocoaError(.coderInvalidValue)
        }
    }

    func encoded() throws -> Data {
        let base = try archive.encoded()
        guard var object = try JSONSerialization.jsonObject(with: base) as? [String: Any] else {
            throw CocoaError(.coderInvalidValue)
        }
        if let mode {
            object["mode"] = mode.rawValue
        }
        if let savedAt {
            object["savedAt"] = Self.timestamp(savedAt)
        }
        return try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
    }

    private static func timestamp(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.string(from: date)
    }

    private static func date(from text: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: text)
    }
}
