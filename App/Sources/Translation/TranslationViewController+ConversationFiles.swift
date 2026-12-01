import UIKit

extension TranslationViewController {
    func startNewFile() {
        guard viewModel.status == .idle else {
            showStopFirst()
            return
        }
        confirmUnsavedChanges { [weak self] in
            self?.viewModel.clear()
        }
    }

    func openLibrary() {
        guard viewModel.status == .idle else {
            showStopFirst()
            return
        }
        confirmUnsavedChanges { [weak self] in
            self?.showLibrary()
        }
    }

    /// Overwrites the open file. With nothing open, asks for a name first.
    /// `done` runs only after the file is written.
    func saveCurrentFile(then done: @escaping () -> Void = {}) {
        guard hasCaptionsToSave() else { return }
        guard let url = viewModel.openFileURL else {
            saveAsNewFile(title: String(localized: "Save"), then: done)
            return
        }
        let saved = commitSave { library in
            try library.overwrite(url, phrases: viewModel.phrases, mode: viewModel.mode, maxPhrases: TranslationViewModel.maxPhrases)
        }
        if saved { done() }
    }

    /// Says “Nothing to Save” when the screen has no captions yet.
    func hasCaptionsToSave() -> Bool {
        guard ConversationArchive(phrases: viewModel.phrases).isEmpty else { return true }
        showAlert(String(localized: "Nothing to Save"), message: String(localized: "There aren’t any captions to save yet."))
        return false
    }

    /// Runs one library write and makes its file the open file.
    func commitSave(_ write: (ConversationLibrary) throws -> ConversationLibrary.Entry) -> Bool {
        do {
            let entry = try write(.live())
            viewModel.noteSaved(to: entry.url)
            UIAccessibility.post(notification: .announcement, argument: String(localized: "Saved"))
            return true
        } catch {
            showAlert(String(localized: "Couldn’t Save"), message: String(localized: "The file couldn’t be written."))
            return false
        }
    }

    private func confirmUnsavedChanges(then proceed: @escaping () -> Void) {
        guard viewModel.shouldConfirmDiscard else {
            proceed()
            return
        }
        let name = viewModel.discardPromptTitle
        let alert = UIAlertController(
            title: String(localized: "Do you want to save the changes made to “\(name)”?"),
            message: nil,
            preferredStyle: .alert
        )
        let save = UIAlertAction(title: String(localized: "Save"), style: .default) { [weak self] _ in
            self?.saveCurrentFile(then: proceed)
        }
        alert.addAction(save)
        alert.addAction(UIAlertAction(title: String(localized: "Don’t Save"), style: .destructive) { _ in
            proceed()
        })
        alert.addAction(UIAlertAction(title: String(localized: "Cancel"), style: .cancel))
        alert.preferredAction = save
        alert.view.tintColor = TranslationTheme.primary
        present(alert, animated: true)
    }

    private func showLibrary() {
        let library = ConversationLibraryViewController(library: .live()) { [weak self] entry in
            self?.open(entry)
        } onDelete: { [weak self] url in
            self?.viewModel.noteLibraryDeleted(url)
        }
        navigationController?.pushViewController(library, animated: true)
    }

    private func open(_ entry: ConversationLibrary.Entry) {
        do {
            let data = try Data(contentsOf: entry.url)
            let document = try ConversationDocument(data: data, maxPhrases: TranslationViewModel.maxPhrases)
            guard viewModel.openSavedFile(document.archive, mode: document.mode, url: entry.url) else {
                showStopFirst()
                return
            }
            navigationController?.popViewController(animated: true)
            UIAccessibility.post(notification: .announcement, argument: String(localized: "Opened"))
        } catch ConversationArchive.FileError.unsupportedVersion {
            showAlert(String(localized: "Couldn’t Open"), message: String(localized: "This version of the file isn’t supported."))
        } catch {
            showAlert(String(localized: "Couldn’t Open"), message: String(localized: "Choose a valid file saved by Translator."))
        }
    }

    private func showStopFirst() {
        showAlert(
            String(localized: "Stop Listening First"),
            message: String(localized: "Stop listening and wait for the last captions to finish.")
        )
    }
}
