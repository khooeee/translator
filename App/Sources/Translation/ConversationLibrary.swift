import Foundation
import TranslatorCore

/// Saved conversations and speeches in Documents/Translator.
/// The quit snapshot in Application Support is not part of this library.
struct ConversationLibrary: Sendable {
    struct Entry: Sendable, Equatable, Identifiable {
        var url: URL
        var title: String
        var savedAt: Date
        var mode: ListeningMode?
        var captionCount: Int

        var id: URL { url }
    }

    enum WriteError: Error {
        case empty
        case missingFile
        case nameTaken
    }

    let directory: URL

    static func live() -> Self {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return Self(directory: documents.appendingPathComponent("Translator", isDirectory: true))
    }

    /// True for a suggested date or a date-and-time name such as
    /// `2026-11-29 22-03-05`, which titles itself by its first caption.
    static func isStamped(_ name: String) -> Bool {
        name.range(of: #"^(?:\d{2}-\d{2}-\d{2}|\d{4}-\d{2}-\d{2} \d{2}-\d{2}-\d{2}(?:-\d+)?)$"#, options: .regularExpression) != nil
    }

    /// Shows a chosen name as is, or the first caption for a date-based name.
    static func title(forFileNamed name: String, archive: ConversationArchive, fallback: String) -> String {
        isStamped(name) ? archive.displayTitle(fallback: fallback) : name
    }

    static func stamp(for date: Date) -> String {
        formatted(date, as: "yyyy-MM-dd HH-mm-ss")
    }

    static func suggestedDateName(for date: Date) -> String {
        formatted(date, as: "yy-MM-dd")
    }

    private static func formatted(_ date: Date, as format: String) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = format
        return formatter.string(from: date)
    }

    func entries(sort: ConversationSort) -> [Entry] {
        let files = FileManager.default
        guard let urls = try? files.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.contentModificationDateKey]) else {
            return []
        }
        let entries = urls.compactMap { url -> Entry? in
            guard url.pathExtension.lowercased() == "json" else { return nil }
            return readEntry(at: url)
        }
        return sort.ordered(entries)
    }

    /// The file for a name chosen in Save As: `Trip to Lisbon.json`.
    func url(named name: String) -> URL {
        directory.appendingPathComponent("\(name).json")
    }

    /// Resolves a stored filename inside this installation's library.
    func openFile(named filename: String) -> (url: URL, document: ConversationDocument)? {
        guard !filename.contains("/"), (filename as NSString).pathExtension.lowercased() == "json" else { return nil }
        let url = directory.appendingPathComponent(filename)
        guard let data = try? Data(contentsOf: url),
              let document = try? ConversationDocument(data: data) else { return nil }
        return (url, document)
    }

    /// Saves under a chosen name, replacing any file already there.
    func write(named name: String, phrases: [Phrase], mode: ListeningMode) throws -> Entry {
        let document = ConversationDocument(phrases: phrases, mode: mode, savedAt: .now)
        return try save(document, to: url(named: name))
    }

    /// Replaces the captions in place. The file name and original save time stay.
    func overwrite(_ url: URL, phrases: [Phrase], mode: ListeningMode) throws -> Entry {
        guard FileManager.default.fileExists(atPath: url.path) else { throw WriteError.missingFile }
        let existing = try Data(contentsOf: url)
        let previous = try ConversationDocument(data: existing)
        let savedAt = previous.savedAt ?? url.modificationDate ?? .now
        let document = ConversationDocument(phrases: phrases, mode: mode, savedAt: savedAt)
        return try save(document, to: url)
    }

    func delete(_ url: URL) throws {
        guard contains(url) else { return }
        try FileManager.default.removeItem(at: url)
    }

    /// Moves a file to a new chosen name and returns its updated row.
    func rename(_ url: URL, to name: String) throws -> Entry {
        guard contains(url), FileManager.default.fileExists(atPath: url.path) else { throw WriteError.missingFile }
        let destination = self.url(named: name)
        if destination.standardizedFileURL != url.standardizedFileURL {
            guard !FileManager.default.fileExists(atPath: destination.path) else { throw WriteError.nameTaken }
            try FileManager.default.moveItem(at: url, to: destination)
        }
        guard let entry = readEntry(at: destination) else { throw CocoaError(.fileReadUnknown) }
        return entry
    }

    private func contains(_ url: URL) -> Bool {
        url.deletingLastPathComponent().standardizedFileURL == directory.standardizedFileURL
    }

    /// Writes a document that has captions and returns its row.
    private func save(_ document: ConversationDocument, to url: URL) throws -> Entry {
        guard !document.archive.isEmpty else { throw WriteError.empty }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try document.encoded().write(to: url, options: .atomic)
        guard let entry = readEntry(at: url) else { throw CocoaError(.fileReadUnknown) }
        return entry
    }

    private func readEntry(at url: URL) -> Entry? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let modified = url.modificationDate ?? .now
        let name = url.nameWithoutExtension
        guard let document = try? ConversationDocument(data: data) else {
            return Entry(url: url, title: name, savedAt: modified, mode: nil, captionCount: 0)
        }
        let savedAt = document.savedAt ?? modified
        let title = Self.title(forFileNamed: name, archive: document.archive, fallback: Self.stamp(for: savedAt))
        return Entry(
            url: url,
            title: title,
            savedAt: savedAt,
            mode: document.mode,
            captionCount: document.archive.captionCount
        )
    }
}
