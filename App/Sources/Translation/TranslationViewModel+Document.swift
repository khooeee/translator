import Foundation

extension TranslationViewModel {
    var shouldConfirmDiscard: Bool {
        hasUnsavedChanges && !ConversationArchive(phrases: phrases).isEmpty
    }

    /// The open file's name as Open… lists it. Nil with no file open.
    var openFileTitle: String? {
        guard let openFileURL else { return nil }
        let name = openFileURL.deletingPathExtension().lastPathComponent
        return ConversationLibrary.title(forFileNamed: name, archive: ConversationArchive(phrases: phrases), fallback: name)
    }

    /// The open file's title, or the title this screen would get if it were saved now.
    var discardPromptTitle: String {
        openFileTitle ?? ConversationArchive(phrases: phrases).displayTitle(fallback: ConversationLibrary.stamp(for: .now))
    }

    func noteSaved(to url: URL) {
        openFileURL = url
        hasUnsavedChanges = false
        persistAutosave()
    }

    func noteLibraryDeleted(_ url: URL) {
        guard openFileURL?.standardizedFileURL == url.standardizedFileURL else { return }
        openFileURL = nil
        hasUnsavedChanges = !ConversationArchive(phrases: phrases).isEmpty
        persistAutosave()
    }
}
