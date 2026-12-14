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
        var hasSummary: Bool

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

    static func stamp(for date: Date, timeZone: TimeZone = .current) -> String {
        formatted(date, as: "yyyy-MM-dd HH-mm-ss", timeZone: timeZone)
    }

    static func suggestedDateName(for date: Date, timeZone: TimeZone = .current) -> String {
        formatted(date, as: "yy-MM-dd", timeZone: timeZone)
    }

    private static func formatted(_ date: Date, as format: String, timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = format
        return formatter.string(from: date)
    }

    func entries(maxPhrases: Int = ConversationArchive.maxCaptions, sort: ConversationSort = .newestFirst) -> [Entry] {
        let files = FileManager.default
        guard let urls = try? files.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.contentModificationDateKey]) else {
            return []
        }
        let entries = urls.compactMap { url -> Entry? in
            guard url.pathExtension.lowercased() == "json" else { return nil }
            return readEntry(at: url, maxPhrases: maxPhrases)
        }
        return sort.ordered(entries)
    }

    /// The file for a name chosen in Save As: `Trip to Lisbon.json`.
    func url(named name: String) -> URL {
        directory.appendingPathComponent("\(name).json")
    }

    /// Resolves a stored filename inside this installation's library.
    func openFile(named filename: String, maxPhrases: Int) -> (url: URL, document: ConversationDocument)? {
        guard !filename.contains("/"), (filename as NSString).pathExtension.lowercased() == "json" else { return nil }
        let url = directory.appendingPathComponent(filename)
        guard let data = try? Data(contentsOf: url),
              let document = try? ConversationDocument(data: data, maxPhrases: maxPhrases) else { return nil }
        return (url, document)
    }

    /// Saves under a chosen name, replacing any file already there.
    func write(
        named name: String,
        archive: ConversationArchive,
        mode: ListeningMode,
        at date: Date = .now,
        maxPhrases: Int = ConversationArchive.maxCaptions
    ) throws -> Entry {
        let document = ConversationDocument(archive: archive, mode: mode, savedAt: date)
        return try save(document, to: url(named: name), maxPhrases: maxPhrases)
    }

    /// Replaces the captions in place. The file name and original save time stay.
    func overwrite(_ url: URL, archive: ConversationArchive, mode: ListeningMode, maxPhrases: Int = ConversationArchive.maxCaptions) throws -> Entry {
        guard FileManager.default.fileExists(atPath: url.path) else { throw WriteError.missingFile }
        let existing = try Data(contentsOf: url)
        let previous = try ConversationDocument(data: existing, maxPhrases: maxPhrases)
        let savedAt = previous.savedAt ?? modificationDate(of: url) ?? .now
        let document = ConversationDocument(archive: archive, mode: mode, savedAt: savedAt)
        return try save(document, to: url, maxPhrases: maxPhrases)
    }

    func delete(_ url: URL) throws {
        guard url.deletingLastPathComponent().standardizedFileURL == directory.standardizedFileURL else { return }
        try FileManager.default.removeItem(at: url)
    }

    /// Moves a file to a new chosen name and returns its updated row.
    func rename(_ url: URL, to name: String, maxPhrases: Int = ConversationArchive.maxCaptions) throws -> Entry {
        guard url.deletingLastPathComponent().standardizedFileURL == directory.standardizedFileURL else { throw WriteError.missingFile }
        guard FileManager.default.fileExists(atPath: url.path) else { throw WriteError.missingFile }
        let destination = self.url(named: name)
        if destination.standardizedFileURL != url.standardizedFileURL {
            guard !FileManager.default.fileExists(atPath: destination.path) else { throw WriteError.nameTaken }
            try FileManager.default.moveItem(at: url, to: destination)
        }
        guard let entry = readEntry(at: destination, maxPhrases: maxPhrases) else { throw CocoaError(.fileReadUnknown) }
        return entry
    }

    /// Writes a document that has captions and returns its row.
    private func save(_ document: ConversationDocument, to url: URL, maxPhrases: Int) throws -> Entry {
        guard !document.archive.isEmpty else { throw WriteError.empty }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try document.encoded().write(to: url, options: .atomic)
        guard let entry = readEntry(at: url, maxPhrases: maxPhrases) else { throw CocoaError(.fileReadUnknown) }
        return entry
    }

    private func readEntry(at url: URL, maxPhrases: Int) -> Entry? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let modified = modificationDate(of: url) ?? .now
        let name = url.deletingPathExtension().lastPathComponent
        guard let document = try? ConversationDocument(data: data, maxPhrases: maxPhrases) else {
            return Entry(url: url, title: name, savedAt: modified, mode: nil, captionCount: 0, hasSummary: false)
        }
        let savedAt = document.savedAt ?? modified
        let title = Self.title(forFileNamed: name, archive: document.archive, fallback: Self.stamp(for: savedAt))
        return Entry(
            url: url,
            title: title,
            savedAt: savedAt,
            mode: document.mode,
            captionCount: document.archive.captionCount,
            hasSummary: document.archive.summary != nil
        )
    }

    private func modificationDate(of url: URL) -> Date? {
        try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
    }
}
