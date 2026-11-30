import Foundation

extension TranslationViewModel {
    var shouldConfirmDiscard: Bool {
        hasUnsavedChanges && !ConversationArchive(phrases: phrases).isEmpty
    }

    /// The open file's title, or the title this screen would get if it were saved now.
    func discardPromptTitle(library: ConversationLibrary) -> String {
        if let openFileURL, let title = library.entries().first(where: { $0.url.standardizedFileURL == openFileURL.standardizedFileURL })?.title {
            return title
        }
        return ConversationArchive(phrases: phrases).displayTitle(fallback: ConversationLibrary.stamp(for: .now))
    }

    func noteSaved(to url: URL) {
        openFileURL = url
        hasUnsavedChanges = false
    }

    func noteLibraryDeleted(_ url: URL) {
        guard openFileURL?.standardizedFileURL == url.standardizedFileURL else { return }
        openFileURL = nil
        hasUnsavedChanges = !ConversationArchive(phrases: phrases).isEmpty
    }
}
