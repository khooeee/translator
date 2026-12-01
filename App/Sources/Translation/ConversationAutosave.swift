import Foundation
import TranslatorCore

/// A private snapshot of the conversation on screen, so a quit can bring it back.
struct ConversationAutosave: Sendable {
    /// How long after leaving the app a relaunch still restores unsaved captions.
    static let resumeWindow: TimeInterval = 10 * 60

    struct Snapshot: Sendable {
        var phrases: [Phrase]
        var mode: ListeningMode
        var openFileURL: URL? = nil
        var hasUnsavedChanges = true
    }

    struct Saved: Sendable {
        var mode: ListeningMode
        var leftAt: Date?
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

    /// A foreground death has no leave time and always comes back. After the app
    /// has left the screen, only a relaunch inside `window` does.
    static func shouldRestore(leftAt: Date?, now: Date, window: TimeInterval = resumeWindow) -> Bool {
        guard let leftAt else { return true }
        return now.timeIntervalSince(leftAt) <= window
    }

    var fileExists: Bool {
        FileManager.default.fileExists(atPath: fileURL.path)
    }

    func load(now: Date = .now, maxPhrases: Int = 2000, library: ConversationLibrary = .live()) -> Saved? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        guard let saved = try? restore(data, now: now, maxPhrases: maxPhrases, library: library) else {
            remove()
            return nil
        }
        return saved
    }

    /// Writes settled captions and the identity of the file they belong to.
    func write(_ snapshot: Snapshot, leftAt: Date?) {
        let archive = ConversationArchive(phrases: snapshot.phrases)
        guard !archive.isEmpty || snapshot.openFileURL != nil else {
            remove()
            return
        }
        do {
            let data = try encoded(archive: archive, snapshot: snapshot, leftAt: leftAt)
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            return
        }
    }

    func remove() {
        try? FileManager.default.removeItem(at: fileURL)
    }

    private func encoded(archive: ConversationArchive, snapshot: Snapshot, leftAt: Date?) throws -> Data {
        let base = try archive.encoded()
        guard var object = try JSONSerialization.jsonObject(with: base) as? [String: Any] else {
            throw CocoaError(.coderInvalidValue)
        }
        object["mode"] = snapshot.mode.rawValue
        if let url = snapshot.openFileURL {
            object["openFileName"] = url.lastPathComponent
            object["hasUnsavedChanges"] = snapshot.hasUnsavedChanges
        }
        if let leftAt {
            object["leftAt"] = Self.timestamp(leftAt)
        } else {
            object.removeValue(forKey: "leftAt")
        }
        return try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
    }

    private func restore(_ data: Data, now: Date, maxPhrases: Int, library: ConversationLibrary) throws -> Saved? {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let modeName = json["mode"] as? String,
              let mode = ListeningMode(rawValue: modeName) else {
            throw CocoaError(.coderInvalidValue)
        }
        let leftAt: Date?
        switch json["leftAt"] {
        case nil, is NSNull:
            leftAt = nil
        case let text as String:
            guard let date = Self.date(from: text) else { throw CocoaError(.coderInvalidValue) }
            leftAt = date
        default:
            throw CocoaError(.coderInvalidValue)
        }

        let isRecent = Self.shouldRestore(leftAt: leftAt, now: now)
        let hasUnsavedChanges = json["hasUnsavedChanges"] as? Bool ?? true
        let openFile = (json["openFileName"] as? String).flatMap { name in
            library.openFile(named: name, maxPhrases: maxPhrases)
        }
        if isRecent, (hasUnsavedChanges || openFile == nil),
           let archive = try? ConversationArchive(data: data, maxPhrases: maxPhrases) {
            return Saved(mode: mode, leftAt: leftAt, archive: archive, openFileURL: openFile?.url, hasUnsavedChanges: true)
        }
        guard let openFile else { return nil }
        return Saved(
            mode: openFile.document.mode ?? mode,
            leftAt: leftAt,
            archive: openFile.document.archive,
            openFileURL: openFile.url,
            hasUnsavedChanges: false
        )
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
