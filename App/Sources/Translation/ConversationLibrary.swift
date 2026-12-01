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
    }

    let directory: URL

    static func live() -> Self {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return Self(directory: documents.appendingPathComponent("Translator", isDirectory: true))
    }

    /// `2026-11-29 22-03-05.json`. A second file in that second is `…-2.json`.
    static func filename(for date: Date, existing: Set<String>, timeZone: TimeZone = .current) -> String {
        let stamp = stamp(for: date, timeZone: timeZone)
        var candidate = "\(stamp).json"
        var suffix = 2
        while existing.contains(candidate) {
            candidate = "\(stamp)-\(suffix).json"
            suffix += 1
        }
        return candidate
    }

    /// True for a suggested date or an imported file's timestamp.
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

    func entries(maxPhrases: Int = 2000) -> [Entry] {
        let files = FileManager.default
        guard let urls = try? files.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.contentModificationDateKey]) else {
            return []
        }
        return urls.compactMap { url in
            guard url.pathExtension.lowercased() == "json" else { return nil }
            return readEntry(at: url, maxPhrases: maxPhrases)
        }.sorted { $0.savedAt > $1.savedAt }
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
    func write(named name: String, phrases: [Phrase], mode: ListeningMode, at date: Date = .now, maxPhrases: Int = 2000) throws -> Entry {
        let document = ConversationDocument(phrases: phrases, mode: mode, savedAt: date)
        guard !document.archive.isEmpty else { throw WriteError.empty }
        let url = url(named: name)
        try write(document, to: url)
        return try requireEntry(at: url, maxPhrases: maxPhrases)
    }

    private func store(_ document: ConversationDocument, namedFor date: Date, maxPhrases: Int) throws -> Entry {
        let name = Self.filename(for: date, existing: Set(entries(maxPhrases: maxPhrases).map(\.url.lastPathComponent)))
        let url = directory.appendingPathComponent(name)
        try write(document, to: url)
        return try requireEntry(at: url, maxPhrases: maxPhrases)
    }

    /// Replaces the captions in place. The file name and original save time stay.
    func overwrite(_ url: URL, phrases: [Phrase], mode: ListeningMode, maxPhrases: Int = 2000) throws -> Entry {
        guard FileManager.default.fileExists(atPath: url.path) else { throw WriteError.missingFile }
        let existing = try Data(contentsOf: url)
        let previous = try ConversationDocument(data: existing, maxPhrases: maxPhrases)
        let savedAt = previous.savedAt ?? modificationDate(of: url) ?? .now
        let document = ConversationDocument(phrases: phrases, mode: mode, savedAt: savedAt)
        guard !document.archive.isEmpty else { throw WriteError.empty }
        try write(document, to: url)
        return try requireEntry(at: url, maxPhrases: maxPhrases)
    }

    func delete(_ url: URL) throws {
        guard url.deletingLastPathComponent().standardizedFileURL == directory.standardizedFileURL else { return }
        try FileManager.default.removeItem(at: url)
    }

    /// Copies an outside file into the library under a new date-time name.
    func importFile(at url: URL, now: Date = .now, maxPhrases: Int = 2000) throws -> Entry {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        let data = try Data(contentsOf: url)
        let document = try ConversationDocument(data: data, maxPhrases: maxPhrases)
        guard !document.archive.isEmpty else { throw WriteError.empty }
        let stored = ConversationDocument(archive: document.archive, mode: document.mode, savedAt: now)
        return try store(stored, namedFor: now, maxPhrases: maxPhrases)
    }

    private func write(_ document: ConversationDocument, to url: URL) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try document.encoded().write(to: url, options: .atomic)
    }

    private func requireEntry(at url: URL, maxPhrases: Int) throws -> Entry {
        guard let entry = readEntry(at: url, maxPhrases: maxPhrases) else { throw CocoaError(.fileReadUnknown) }
        return entry
    }

    private func readEntry(at url: URL, maxPhrases: Int) -> Entry? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let modified = modificationDate(of: url) ?? .now
        let name = url.deletingPathExtension().lastPathComponent
        guard let document = try? ConversationDocument(data: data, maxPhrases: maxPhrases) else {
            return Entry(
                url: url,
                title: name,
                savedAt: modified,
                mode: nil,
                captionCount: 0
            )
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

    private func modificationDate(of url: URL) -> Date? {
        try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
    }
}
