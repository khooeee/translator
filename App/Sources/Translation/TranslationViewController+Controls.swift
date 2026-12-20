import TranslatorCore
import UIKit

/// The bottom row: the speech and Face to Face toggles, then Converse and Speech. The
/// button that started listening becomes Stop. Once the file has captions,
/// only its mode's button shows.
extension TranslationViewController {
    func configureButtons() {
        configureListeningButton(converseButton, mode: .conversation)
        configureListeningButton(speechButton, mode: .speech)

        speakButton.translatesAutoresizingMaskIntoConstraints = false
        speakButton.accessibilityLabel = String(localized: "Speak Translations", bundle: .appLanguage)
        speakButton.accessibilityHint = String(localized: "Reads translations aloud. Listening continues on supported headphone routes.", bundle: .appLanguage)
        speakButton.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.viewModel.setSpeaksTranslations(!self.viewModel.speaksTranslations)
        }, for: .primaryActionTriggered)

        var jump = TranslationTheme.pill(fill: TranslationTheme.translated, foreground: TranslationTheme.accent)
        jump.buttonSize = .large
        jump.title = String(localized: "Jump to Latest", bundle: .appLanguage)
        jump.image = UIImage(systemName: "forward.end.fill")
        jump.imagePadding = 8
        jumpButton.configuration = jump
        jumpButton.accessibilityHint = String(localized: "Interrupts playback and speaks the newest available translation.", bundle: .appLanguage)
        jumpButton.isHidden = true
        jumpButton.translatesAutoresizingMaskIntoConstraints = false
        jumpButton.addAction(UIAction { [weak self] _ in
            self?.viewModel.jumpToLatestSpeech()
        }, for: .primaryActionTriggered)
    }

    private func configureListeningButton(_ button: UIButton, mode: ListeningMode) {
        TranslationTheme.configurePrimaryButton(button) { configuration in
            configuration.imagePadding = 6
            configuration.contentInsets = NSDirectionalEdgeInsets(top: 14, leading: 12, bottom: 14, trailing: 12)
            configuration.titleLineBreakMode = .byTruncatingTail
            configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
                var attributes = attributes
                attributes.font = TranslationTheme.rounded(.preferredFont(forTextStyle: .headline))
                return attributes
            }
        }
        // Two buttons share the row; shrink a long title before cutting it off.
        button.titleLabel?.adjustsFontSizeToFitWidth = true
        button.titleLabel?.minimumScaleFactor = 0.7
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addAction(UIAction { [weak self] _ in self?.viewModel.toggle(mode) }, for: .primaryActionTriggered)
    }

    func renderListeningButtons() {
        let status = viewModel.status
        let showsFaceToFace = wantsFaceToFace
        let showsBothModes = viewModel.lockedMode == nil && (!usesCompactLayout || !status.isRunning) && !showsFaceToFace
        // Face to Face is a conversation, so only Converse shows.
        let shownMode = showsFaceToFace ? .conversation : viewModel.mode
        if !showsBothModes { equalListeningButtonWidths.isActive = false }
        let buttons: [(UIButton, ListeningMode)] = [(converseButton, .conversation), (speechButton, .speech)]
        for (button, mode) in buttons {
            let active = status.isRunning && viewModel.mode == mode
            var configuration = button.configuration ?? .filled()
            configuration.contentInsets.top = usesCompactLayout ? 8 : 14
            configuration.contentInsets.bottom = configuration.contentInsets.top
            if active {
                configuration.title = String(localized: "Stop", bundle: .appLanguage)
                configuration.image = UIImage(systemName: "stop.fill")
                configuration.baseBackgroundColor = TranslationTheme.stop
                button.accessibilityHint = String(localized: "Stops listening and releases the microphone.", bundle: .appLanguage)
            } else {
                configuration.baseBackgroundColor = TranslationTheme.primary
                switch mode {
                case .conversation:
                    configuration.title = String(localized: "Converse", bundle: .appLanguage)
                    configuration.image = UIImage(systemName: "bubble.left.and.bubble.right.fill")
                    button.accessibilityHint = String(localized: "Translates a conversation both ways between the From and To languages.", bundle: .appLanguage)
                case .speech:
                    configuration.title = String(localized: "Speech", bundle: .appLanguage)
                    configuration.image = UIImage(systemName: "mic.fill")
                    button.accessibilityHint = String(localized: "Follows one person speaking and translates whole sentences into the To language.", bundle: .appLanguage)
                }
            }
            button.configuration = configuration
            button.isEnabled = !status.isRunning || active
            // A single button is the running mode's, or the file's.
            button.isHidden = !showsBothModes && mode != shownMode
        }
        equalListeningButtonWidths.isActive = showsBothModes
        renderFaceToFace()
    }

    func renderSpeechToggle() {
        let on = viewModel.speaksTranslations
        var configuration = TranslationTheme.pill(
            fill: on ? TranslationTheme.original : TranslationTheme.translated,
            foreground: on ? TranslationTheme.accent : TranslationTheme.secondaryText
        )
        configuration.image = UIImage(systemName: on ? "speaker.wave.2.fill" : "speaker.slash.fill")
        speakButton.configuration = configuration
        speakButton.accessibilityValue = on ? String(localized: "On", bundle: .appLanguage) : String(localized: "Off", bundle: .appLanguage)
        renderJumpButton()
    }
}
