import Foundation
import TranslatorCore

/// A private snapshot of the conversation on screen, so a quit can bring it back.
struct ConversationAutosave: Sendable {
    struct Snapshot: Sendable {
        var phrases: [Phrase]
        var summary: TranscriptSummary?
        var mode: ListeningMode
        var openFileURL: URL? = nil
        var hasUnsavedChanges = true
    }

    struct Saved: Sendable {
        var mode: ListeningMode
        var archive: ConversationArchive
        var openFileURL: URL?
        var hasUnsavedChanges: Bool
    }

    private let fileURL: URL

    init(directory: URL) {
        fileURL = directory.appendingPathComponent("conversation.json")
    }

    /// The snapshot for this install, under Application Support.
    static func live() -> Self {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return Self(directory: support.appendingPathComponent("Translator", isDirectory: true))
    }

    var fileExists: Bool {
        FileManager.default.fileExists(atPath: fileURL.path)
    }

    func load(maxPhrases: Int = ConversationArchive.maxCaptions, library: ConversationLibrary = .live()) -> Saved? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        guard let saved = try? restore(data, maxPhrases: maxPhrases, library: library) else {
            remove()
            return nil
        }
        return saved
    }

    /// Writes settled captions and the identity of the file they belong to.
    func write(_ snapshot: Snapshot) {
        let archive = ConversationArchive(phrases: snapshot.phrases, summary: snapshot.summary)
        guard !archive.isEmpty || snapshot.openFileURL != nil else {
            remove()
            return
        }
        do {
            let data = try encoded(archive: archive, snapshot: snapshot)
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            return
        }
    }

    func remove() {
        try? FileManager.default.removeItem(at: fileURL)
    }

    private func encoded(archive: ConversationArchive, snapshot: Snapshot) throws -> Data {
        var fields: [String: Any] = ["mode": snapshot.mode.rawValue]
        if let url = snapshot.openFileURL {
            fields["openFileName"] = url.lastPathComponent
            fields["hasUnsavedChanges"] = snapshot.hasUnsavedChanges
        }
        return try archive.encoded(adding: fields)
    }

    private func restore(_ data: Data, maxPhrases: Int, library: ConversationLibrary) throws -> Saved? {
        let json = try ConversationArchive.fields(of: data)
        guard let modeName = json["mode"] as? String, let mode = ListeningMode(rawValue: modeName) else {
            throw CocoaError(.coderInvalidValue)
        }
        let hasUnsavedChanges = json["hasUnsavedChanges"] as? Bool ?? true
        let openFile = (json["openFileName"] as? String).flatMap { name in
            library.openFile(named: name, maxPhrases: maxPhrases)
        }
        if (hasUnsavedChanges || openFile == nil),
           let archive = try? ConversationArchive(data: data, maxPhrases: maxPhrases) {
            return Saved(mode: mode, archive: archive, openFileURL: openFile?.url, hasUnsavedChanges: true)
        }
        guard let openFile else { return nil }
        return Saved(
            mode: openFile.document.mode ?? mode,
            archive: openFile.document.archive,
            openFileURL: openFile.url,
            hasUnsavedChanges: false
        )
    }
}
