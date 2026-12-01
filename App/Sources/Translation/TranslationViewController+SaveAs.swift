import UIKit

extension TranslationViewController {
    /// Asks for a name, then saves the captions under it and switches to that file.
    func saveAsNewFile() {
        guard hasCaptionsToSave() else { return }
        let suggestion = suggestedSaveName()
        let alert = UIAlertController(
            title: String(localized: "Save As"),
            message: String(localized: "Enter a name for this file."),
            preferredStyle: .alert
        )
        let save = UIAlertAction(title: String(localized: "Save"), style: .default) { [weak self, weak alert] _ in
            guard let self, let name = ConversationFileName.clean(alert?.textFields?.first?.text ?? "") else { return }
            self.save(named: name)
        }
        alert.addTextField { field in
            field.text = suggestion
            field.placeholder = String(localized: "Name")
            field.clearButtonMode = .whileEditing
            field.autocapitalizationType = .sentences
            field.returnKeyType = .done
            field.addAction(UIAction { [weak save, weak field] _ in
                save?.isEnabled = ConversationFileName.clean(field?.text ?? "") != nil
            }, for: .editingChanged)
        }
        alert.addAction(UIAlertAction(title: String(localized: "Cancel"), style: .cancel))
        alert.addAction(save)
        alert.preferredAction = save
        present(alert, animated: true) { [weak alert] in
            // Select the suggestion so typing replaces it.
            guard let field = alert?.textFields?.first else { return }
            field.selectedTextRange = field.textRange(from: field.beginningOfDocument, to: field.endOfDocument)
        }
    }

    /// The open file's name when someone chose it, otherwise the current date and time.
    private func suggestedSaveName() -> String {
        if let url = viewModel.openFileURL {
            let name = url.deletingPathExtension().lastPathComponent
            if !ConversationLibrary.isStamped(name) { return name }
        }
        return ConversationLibrary.stamp(for: .now)
    }

    private func save(named name: String) {
        guard FileManager.default.fileExists(atPath: ConversationLibrary.live().url(named: name).path) else {
            write(named: name)
            return
        }
        let alert = UIAlertController(
            title: String(localized: "“\(name)” already exists. Do you want to replace it?"),
            message: String(localized: "Its captions will be replaced with the ones on screen."),
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: String(localized: "Cancel"), style: .cancel))
        alert.addAction(UIAlertAction(title: String(localized: "Replace"), style: .destructive) { [weak self] _ in
            self?.write(named: name)
        })
        present(alert, animated: true)
    }

    private func write(named name: String) {
        commitSave { library in
            try library.write(named: name, phrases: viewModel.phrases, mode: viewModel.mode, maxPhrases: TranslationViewModel.maxPhrases)
        }
    }
}
