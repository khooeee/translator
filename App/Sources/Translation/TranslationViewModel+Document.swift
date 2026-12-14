import Foundation

extension TranslationViewModel {
    /// The settled captions on screen, as they would be saved.
    var archive: ConversationArchive {
        ConversationArchive(phrases: phrases, summary: summary)
    }

    var shouldConfirmDiscard: Bool {
        hasUnsavedChanges && !archive.isEmpty
    }

    /// The open file's name as Open… lists it. Nil with no file open.
    var openFileTitle: String? {
        guard let openFileURL else { return nil }
        let name = openFileURL.deletingPathExtension().lastPathComponent
        return ConversationLibrary.title(forFileNamed: name, archive: archive, fallback: name)
    }

    /// The open file's title, or the title this screen would get if it were saved now.
    var discardPromptTitle: String {
        openFileTitle ?? archive.displayTitle(fallback: ConversationLibrary.stamp(for: .now))
    }

    func noteSaved(to url: URL) {
        openFileURL = url
        hasUnsavedChanges = false
        persistAutosave()
    }

    /// Points the open file at its renamed library file. Content is unchanged.
    func noteLibraryRenamed(from url: URL, to newURL: URL) {
        guard openFileURL?.standardizedFileURL == url.standardizedFileURL else { return }
        openFileURL = newURL
        persistAutosave()
    }

    func noteLibraryDeleted(_ url: URL) {
        guard openFileURL?.standardizedFileURL == url.standardizedFileURL else { return }
        openFileURL = nil
        hasUnsavedChanges = !archive.isEmpty
        persistAutosave()
    }
}
