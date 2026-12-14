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
        let json = try ConversationArchive.fields(of: data)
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
            guard let date = Self.timestampFormatter().date(from: text) else { throw CocoaError(.coderInvalidValue) }
            savedAt = date
        default:
            throw CocoaError(.coderInvalidValue)
        }
    }

    func encoded() throws -> Data {
        var fields: [String: Any] = [:]
        fields["mode"] = mode?.rawValue
        fields["savedAt"] = savedAt.map(Self.timestampFormatter().string(from:))
        return try archive.encoded(adding: fields)
    }

    private static func timestampFormatter() -> ISO8601DateFormatter {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }
}
