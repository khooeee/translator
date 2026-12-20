import UIKit

extension TranslationViewController {
    /// Asks for a name, then saves the captions under it and switches to that file.
    /// `done` runs only after the file is written.
    func saveAsNewFile(title: String = String(localized: "Save As", bundle: .appLanguage), then done: @escaping () -> Void = {}) {
        guard hasCaptionsToSave() else { return }
        let prompt = SavePromptViewController(.fileName(
            title: title,
            actionTitle: String(localized: "Save", bundle: .appLanguage),
            suggestion: suggestedSaveName(),
            save: { [weak self] name in self?.save(named: name, then: done) }
        ))
        present(prompt, animated: true)
    }

    /// The open file's name when someone chose it, otherwise today's date.
    private func suggestedSaveName() -> String {
        if let url = viewModel.openFileURL {
            let name = url.deletingPathExtension().lastPathComponent
            if !ConversationLibrary.isStamped(name) { return name }
        }
        return ConversationLibrary.suggestedDateName(for: .now)
    }

    private func save(named name: String, then done: @escaping () -> Void) {
        guard FileManager.default.fileExists(atPath: ConversationLibrary.live().url(named: name).path) else {
            write(named: name, then: done)
            return
        }
        let alert = UIAlertController(
            title: String(localized: "“\(name)” already exists. Do you want to replace it?", bundle: .appLanguage),
            message: String(localized: "Its captions will be replaced with the ones on screen.", bundle: .appLanguage),
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: String(localized: "Cancel", bundle: .appLanguage), style: .cancel))
        alert.addAction(UIAlertAction(title: String(localized: "Replace", bundle: .appLanguage), style: .destructive) { [weak self] _ in
            self?.write(named: name, then: done)
        })
        present(alert, animated: true)
    }

    private func write(named name: String, then done: () -> Void) {
        let saved = commitSave { library in
            try library.write(named: name, phrases: viewModel.phrases, mode: viewModel.mode, maxPhrases: TranslationViewModel.maxPhrases)
        }
        if saved { done() }
    }
}
