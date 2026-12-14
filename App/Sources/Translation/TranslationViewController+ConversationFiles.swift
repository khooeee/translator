import UIKit

extension TranslationViewController {
    func showFileInfo() {
        guard let url = viewModel.openFileURL, let name = viewModel.openFileTitle else { return }
        var fields = [
            String(localized: "Name: \(name)"),
            String(localized: "Mode: \(viewModel.mode.displayName)"),
            String(localized: "Captions: \(viewModel.archive.captionCount.formatted())"),
        ]
        if viewModel.hasUnsavedChanges {
            fields.append(String(localized: "Status: Unsaved changes"))
        }
        // The document keeps its original save date even when overwritten.
        if let modified = try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate {
            fields.append(String(localized: "Last saved: \(modified.formatted(date: .abbreviated, time: .shortened))"))
        }

        let text = UITextView()
        text.text = fields.joined(separator: "\n\n")
        text.font = TranslationTheme.rounded(.preferredFont(forTextStyle: .body))
        text.adjustsFontForContentSizeCategory = true
        text.isEditable = false
        text.backgroundColor = TranslationTheme.canvas
        text.textContainerInset = UIEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)

        let details = UIViewController()
        details.title = String(localized: "File Info")
        details.view = text
        details.navigationItem.rightBarButtonItem = UIBarButtonItem(systemItem: .close, primaryAction: UIAction { [weak details] _ in
            details?.dismiss(animated: true)
        })
        let sheet = UINavigationController(rootViewController: details)
        sheet.modalPresentationStyle = .pageSheet
        sheet.sheetPresentationController?.detents = [.custom { min(300, $0.maximumDetentValue) }, .large()]
        sheet.sheetPresentationController?.prefersGrabberVisible = true
        present(sheet, animated: true)
    }

    func startNewFile() {
        replaceScreen { $0.viewModel.clear() }
    }

    func openLibrary() {
        replaceScreen { $0.showLibrary() }
    }

    func openSummary() {
        guard viewModel.status == .idle else { return showStopFirst() }
        let transcript = viewModel.transcript(.original)
        guard !transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            showAlert(String(localized: "Nothing to Summarize"), message: String(localized: "Listen or open a saved transcript first."))
            return
        }
        let options = SummaryOptionsViewController(client: client, transcript: transcript, viewModel: viewModel)
        navigationController?.pushViewController(options, animated: true)
    }

    /// Runs an action that replaces the captions on screen, once listening
    /// has stopped and any unsaved changes are saved or discarded.
    private func replaceScreen(with action: @escaping (TranslationViewController) -> Void) {
        guard viewModel.status == .idle else {
            showStopFirst()
            return
        }
        confirmUnsavedChanges { [weak self] in
            if let self { action(self) }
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
            try library.overwrite(url, archive: viewModel.archive, mode: viewModel.mode, maxPhrases: TranslationViewModel.maxPhrases)
        }
        if saved { done() }
    }

    /// Says “Nothing to Save” when the screen has no captions yet.
    func hasCaptionsToSave() -> Bool {
        guard viewModel.archive.isEmpty else { return true }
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
        let prompt = SavePromptViewController(.unsavedChanges(
            fileName: viewModel.discardPromptTitle,
            save: { [weak self] in self?.saveCurrentFile(then: proceed) },
            discard: proceed
        ))
        present(prompt, animated: true)
    }

    private func showLibrary() {
        let library = ConversationLibraryViewController(library: .live()) { [weak self] entry in
            self?.open(entry)
        } onRename: { [weak self] from, to in
            self?.viewModel.noteLibraryRenamed(from: from, to: to)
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
