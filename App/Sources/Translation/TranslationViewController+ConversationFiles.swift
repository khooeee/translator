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

    @discardableResult
    func saveCurrentFile() -> Bool {
        save(overwriting: true)
    }

    func saveAsNewFile() {
        _ = save(overwriting: false)
    }

    private func save(overwriting: Bool) -> Bool {
        let archive = ConversationArchive(phrases: viewModel.phrases)
        guard !archive.isEmpty else {
            showAlert(String(localized: "Nothing to Save"), message: String(localized: "There aren’t any captions to save yet."))
            return false
        }
        let library = ConversationLibrary.live()
        do {
            let entry: ConversationLibrary.Entry
            if overwriting, let url = viewModel.openFileURL {
                entry = try library.overwrite(url, phrases: viewModel.phrases, mode: viewModel.mode, maxPhrases: TranslationViewModel.maxPhrases)
            } else {
                entry = try library.writeNew(phrases: viewModel.phrases, mode: viewModel.mode, maxPhrases: TranslationViewModel.maxPhrases)
            }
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
        let name = viewModel.discardPromptTitle(library: ConversationLibrary.live())
        let alert = UIAlertController(
            title: String(localized: "Do you want to save the changes made to “\(name)”?"),
            message: nil,
            preferredStyle: .alert
        )
        let save = UIAlertAction(title: String(localized: "Save"), style: .default) { [weak self] _ in
            guard let self, self.saveCurrentFile() else { return }
            proceed()
        }
        alert.addAction(save)
        alert.addAction(UIAlertAction(title: String(localized: "Don’t Save"), style: .destructive) { _ in
            proceed()
        })
        alert.addAction(UIAlertAction(title: String(localized: "Cancel"), style: .cancel))
        alert.preferredAction = save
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
