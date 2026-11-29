import TranslatorCore
import UIKit

/// The bottom row: the speech toggle, then Converse and Speech. The
/// button that started listening becomes Stop.
extension TranslationViewController {
    func configureButtons() {
        configureListeningButton(converseButton, mode: .conversation)
        configureListeningButton(speechButton, mode: .speech)

        speakButton.translatesAutoresizingMaskIntoConstraints = false
        speakButton.accessibilityLabel = String(localized: "Speak Translations")
        speakButton.accessibilityHint = String(localized: "Reads translations aloud. Listening continues on supported headphone routes.")
        speakButton.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.viewModel.setSpeaksTranslations(!self.viewModel.speaksTranslations)
        }, for: .primaryActionTriggered)

        var jump = TranslationTheme.pill(fill: TranslationTheme.translated, foreground: TranslationTheme.accent)
        jump.buttonSize = .large
        jump.title = String(localized: "Jump to Latest")
        jump.image = UIImage(systemName: "forward.end.fill")
        jump.imagePadding = 8
        jumpButton.configuration = jump
        jumpButton.accessibilityHint = String(localized: "Interrupts playback and speaks the newest available translation.")
        jumpButton.isHidden = true
        jumpButton.translatesAutoresizingMaskIntoConstraints = false
        jumpButton.addAction(UIAction { [weak self] _ in
            self?.viewModel.jumpToLatestSpeech()
        }, for: .primaryActionTriggered)
    }

    private func configureListeningButton(_ button: UIButton, mode: ListeningMode) {
        var configuration = UIButton.Configuration.filled()
        configuration.cornerStyle = .capsule
        configuration.buttonSize = .large
        configuration.imagePadding = 6
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 14, leading: 12, bottom: 14, trailing: 12)
        configuration.baseForegroundColor = .white
        configuration.titleLineBreakMode = .byTruncatingTail
        configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
            var attributes = attributes
            attributes.font = TranslationTheme.rounded(.preferredFont(forTextStyle: .headline))
            return attributes
        }
        button.configuration = configuration
        button.configurationUpdateHandler = { button in
            guard var configuration = button.configuration else { return }
            let gradient = configuration.baseBackgroundColor == TranslationTheme.primary && button.isEnabled && !button.isHighlighted
            configuration.background.image = gradient ? TranslationTheme.startBackground : nil
            button.configuration = configuration
        }
        // Two buttons share the row; shrink a long title before cutting it off.
        button.titleLabel?.adjustsFontSizeToFitWidth = true
        button.titleLabel?.minimumScaleFactor = 0.7
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addAction(UIAction { [weak self] _ in self?.viewModel.toggle(mode) }, for: .primaryActionTriggered)
    }

    func renderListeningButtons() {
        let status = viewModel.status
        let showsBothModes = !usesCompactLayout || !status.isRunning
        if !showsBothModes { equalListeningButtonWidths.isActive = false }
        let buttons: [(UIButton, ListeningMode)] = [(converseButton, .conversation), (speechButton, .speech)]
        for (button, mode) in buttons {
            let active = status.isRunning && viewModel.mode == mode
            var configuration = button.configuration ?? .filled()
            configuration.contentInsets.top = usesCompactLayout ? 8 : 14
            configuration.contentInsets.bottom = configuration.contentInsets.top
            if active {
                configuration.title = String(localized: "Stop")
                configuration.image = UIImage(systemName: "stop.fill")
                configuration.baseBackgroundColor = TranslationTheme.stop
                button.accessibilityHint = String(localized: "Stops listening and releases the microphone.")
            } else {
                configuration.baseBackgroundColor = TranslationTheme.primary
                switch mode {
                case .conversation:
                    configuration.title = String(localized: "Converse")
                    configuration.image = UIImage(systemName: "bubble.left.and.bubble.right.fill")
                    button.accessibilityHint = String(localized: "Translates a conversation both ways between the From and To languages.")
                case .speech:
                    configuration.title = String(localized: "Speech")
                    configuration.image = UIImage(systemName: "mic.fill")
                    button.accessibilityHint = String(localized: "Follows one person speaking and translates whole sentences into the To language.")
                }
            }
            button.configuration = configuration
            button.isEnabled = !status.isRunning || active
            button.isHidden = !showsBothModes && !active
        }
        equalListeningButtonWidths.isActive = showsBothModes
    }

    func renderSpeechToggle() {
        let on = viewModel.speaksTranslations
        var configuration = TranslationTheme.pill(
            fill: on ? TranslationTheme.original : TranslationTheme.translated,
            foreground: on ? TranslationTheme.accent : TranslationTheme.secondaryText
        )
        configuration.image = UIImage(systemName: on ? "speaker.wave.2.fill" : "speaker.slash.fill")
        speakButton.configuration = configuration
        speakButton.accessibilityValue = on ? String(localized: "On") : String(localized: "Off")
        renderJumpButton()
    }
}
