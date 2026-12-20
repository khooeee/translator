import TranslatorCore
import UIKit

/// Face to Face: the bottom-row toggle that splits the captions for two people
/// across the phone, and what makes room for the split while it shows.
extension TranslationViewController {
    /// Converse is running, or the file was made in Converse.
    var canShowFaceToFace: Bool {
        viewModel.lockedMode == .conversation || (viewModel.isRunning && viewModel.mode == .conversation)
    }

    var wantsFaceToFace: Bool {
        faceToFacePreference.isOn && canShowFaceToFace
    }

    func configureFaceToFace() {
        faceToFaceButton.translatesAutoresizingMaskIntoConstraints = false
        faceToFaceButton.accessibilityLabel = String(localized: "Face to Face", bundle: .appLanguage)
        faceToFaceButton.accessibilityHint = String(localized: "Splits the screen so the person across from you reads the conversation in their language.", bundle: .appLanguage)
        faceToFaceButton.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            faceToFacePreference.set(!faceToFacePreference.isOn)
            renderListeningButtons()
        }, for: .primaryActionTriggered)

        faceToFaceView.isHidden = true
        faceToFaceView.onChooseLanguage = { [weak self] mode in self?.openLanguagePicker(mode) }
        faceToFaceView.onCopy = { [weak self] text in self?.copy(text) }
    }

    func renderFaceToFace() {
        renderFaceToFaceButton()
        let shown = wantsFaceToFace
        guard shown != isFaceToFaceShown else { return }
        isFaceToFaceShown = shown
        if shown {
            faceToFaceView.reload()
            if captionScrollMode == .spoken { captionScrollMode = .latest }
        }
        faceToFaceView.isHidden = !shown
        tableView.isHidden = shown
        renderLanguageRow()
        updatePictureInPictureSource()
        if navigationController?.topViewController === self {
            navigationController?.setNavigationBarHidden(shown, animated: !UIAccessibility.isReduceMotionEnabled)
        }
        navigationController?.setNeedsUpdateOfSupportedInterfaceOrientations()
        if view.window != nil { UIAccessibility.post(notification: .screenChanged, argument: nil) }
    }

    func renderLanguageRow() {
        applyLanguageRowShown?(!usesCompactLayout && !isFaceToFaceShown)
    }

    private func renderFaceToFaceButton() {
        let on = faceToFacePreference.isOn
        var configuration = TranslationTheme.pill(
            fill: on ? TranslationTheme.original : TranslationTheme.translated,
            foreground: on ? TranslationTheme.accent : TranslationTheme.secondaryText
        )
        configuration.image = UIImage(systemName: on ? "person.line.dotted.person.fill" : "person.line.dotted.person")
        faceToFaceButton.configuration = configuration
        faceToFaceButton.accessibilityValue = on ? String(localized: "On", bundle: .appLanguage) : String(localized: "Off", bundle: .appLanguage)
        faceToFaceButton.isHidden = !canShowFaceToFace
    }
}
