import AVKit
import TranslatorCore
import UIKit

extension TranslationViewController {
    func configureNavigationItems() {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.titleTextAttributes = [
            .font: TranslationTheme.rounded(.systemFont(ofSize: 19, weight: .bold)),
            .foregroundColor: TranslationTheme.accent,
        ]
        if #available(iOS 26, *) {
            appearance.subtitleTextAttributes = [
                .font: TranslationTheme.rounded(.systemFont(ofSize: 13, weight: .medium)),
                .foregroundColor: TranslationTheme.secondaryText,
            ]
        }
        navigationItem.standardAppearance = appearance
        navigationItem.scrollEdgeAppearance = appearance
        // The title shows the open file's name; screens pushed from here go back to the app.
        navigationItem.backButtonTitle = String(localized: "Translator")

        func copyAction(_ content: TranslationViewModel.TranscriptContent, title: String, icon: String) -> UIAction {
            UIAction(title: title, image: UIImage(systemName: icon)) { [weak self] _ in
                guard let self else { return }
                self.copy(self.viewModel.transcript(content))
            }
        }

        let newConversation = UIAction(title: String(localized: "New"), image: UIImage(systemName: "doc.badge.plus")) { [weak self] _ in
            self?.startNewFile()
        }
        let open = UIAction(title: String(localized: "Open…"), image: UIImage(systemName: "folder")) { [weak self] _ in
            self?.openLibrary()
        }
        let save = UIAction(title: String(localized: "Save"), image: UIImage(systemName: "square.and.arrow.down")) { [weak self] _ in
            self?.saveCurrentFile()
        }
        let saveAs = UIAction(title: String(localized: "Save As…"), image: UIImage(systemName: "square.and.arrow.down.on.square")) { [weak self] _ in
            self?.saveAsNewFile()
        }
        let apiKey = UIAction(title: String(localized: "Inworld API Key"), image: UIImage(systemName: "key")) { [weak self] _ in
            self?.openAPIKeySettings()
        }
        let voice = UIAction(title: String(localized: "Voice"), image: UIImage(systemName: "waveform")) { [weak self] _ in
            self?.openVoiceSettings()
        }
        let speed = UIAction(title: String(localized: "Speed"), image: UIImage(systemName: "speedometer")) { [weak self] _ in
            self?.openSpeedSettings()
        }
        let conversation = UIMenu(options: .displayInline, children: [newConversation, open, save, saveAs])
        let copy = UIMenu(options: .displayInline, children: [
            copyAction(.original, title: String(localized: "Copy Original"), icon: "text.quote"),
            copyAction(.translation, title: String(localized: "Copy Translation"), icon: "doc.on.doc"),
            copyAction(.both, title: String(localized: "Copy Both"), icon: "doc.on.clipboard"),
        ])
        let settings = UIMenu(options: .displayInline, children: [apiKey, voice, speed])
        let audio = AudioRouteMenu.make(router: audioRouter) { [weak self] in
            self?.routePicker.present()
        }
        routePicker.onDismiss = { [audioRouter] in audioRouter.outputPicked() }
        let menu = UIMenu(children: [captionScrollingMenu(), conversation, copy, settings, audio])
        let more = UIBarButtonItem(image: UIImage(systemName: "ellipsis.circle"), menu: menu)
        more.preferredMenuElementOrder = .fixed
        more.accessibilityLabel = String(localized: "More")
        navigationItem.rightBarButtonItem = more

        guard let pictureInPicture else { return }
        let pictureButton = UIBarButtonItem(image: AVPictureInPictureController.pictureInPictureButtonStartImage, primaryAction: UIAction { [weak self] _ in
            guard let self, let pictureInPicture = self.pictureInPicture else { return }
            self.updatePictureInPicture(pictureInPicture)
            pictureInPicture.toggle()
        })
        pictureButton.accessibilityLabel = String(localized: "Start Picture in Picture")
        pictureButton.isEnabled = false
        pictureInPictureButton = pictureButton
        navigationItem.rightBarButtonItems = [more, pictureButton]
        pictureInPicture.onStateChanged = { [weak self] in self?.renderPictureInPictureButton() }
        pictureInPicture.onStartFailed = { [weak self] in
            guard let self, self.view.window?.windowScene?.activationState == .foregroundActive,
                  self.presentedViewController == nil else { return }
            self.showAlert(String(localized: "Picture in Picture Unavailable"), message: String(localized: "iOS couldn’t open the floating caption window."))
        }
    }

    private func captionScrollingMenu() -> UIMenu {
        UIMenu(options: .displayInline, children: [
            UIDeferredMenuElement.uncached { [weak self] completion in
                guard let self else {
                    completion([])
                    return
                }
                let action = UIAction(
                    title: String(localized: "Follow Spoken Caption"),
                    image: UIImage(systemName: "captions.bubble"),
                    attributes: self.viewModel.speaksTranslations ? [] : .disabled,
                    state: self.captionScrollMode == .spoken ? .on : .off
                ) { [weak self] _ in
                    guard let self, self.viewModel.speaksTranslations else { return }
                    self.setFollowingSpokenCaption(self.captionScrollMode != .spoken)
                }
                completion([action])
            },
        ])
    }

    func configureHeader() {
        configureLanguageButton(sourceButton, mode: .source)
        configureLanguageButton(targetButton, mode: .target)

        var configuration = UIButton.Configuration.plain()
        configuration.image = UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold))
        configuration.imagePlacement = .trailing
        configuration.imagePadding = 6
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8)
        configuration.titleLineBreakMode = .byTruncatingTail
        compactLanguageButton.configuration = configuration
        compactLanguageButton.accessibilityLabel = String(localized: "Languages")
        compactLanguageButton.showsMenuAsPrimaryAction = true
        compactLanguageButton.menu = UIMenu(children: [
            UIAction(title: LanguagePickerViewController.Mode.source.title) { [weak self] _ in self?.openLanguagePicker(.source) },
            UIAction(title: LanguagePickerViewController.Mode.target.title) { [weak self] _ in self?.openLanguagePicker(.target) },
        ])
    }

    func openLanguagePicker(_ mode: LanguagePickerViewController.Mode) {
        guard viewModel.canChangeLanguages else { return }
        let current = mode == .source ? viewModel.sourceLanguage : viewModel.targetLanguage
        let picker = LanguagePickerViewController(mode: mode, current: current) { [weak self] language in
            switch mode {
            case .source:
                self?.viewModel.setSourceLanguage(language)
            case .target:
                if let language { self?.viewModel.setTargetLanguage(language) }
            }
        }
        navigationController?.pushViewController(picker, animated: true)
    }

    func configureLanguageButton(_ button: UIButton, mode: LanguagePickerViewController.Mode) {
        let fill = mode == .source ? TranslationTheme.original : TranslationTheme.translated
        button.configuration = TranslationTheme.pill(fill: fill, foreground: TranslationTheme.accent)
        button.configuration?.buttonSize = .small
        button.configuration?.titleLineBreakMode = .byTruncatingTail
        button.configuration?.image = UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold))
        button.configuration?.imagePlacement = .trailing
        button.configuration?.imagePadding = 6
        button.titleLabel?.adjustsFontSizeToFitWidth = true
        button.titleLabel?.minimumScaleFactor = 0.6
        button.configurationUpdateHandler = { button in
            guard var configuration = button.configuration else { return }
            let textColor = button.isEnabled ? TranslationTheme.accent : TranslationTheme.secondaryText
            let stacked = Self.stacksLanguagePickers(in: button.traitCollection)
            configuration.titleLineBreakMode = stacked ? .byWordWrapping : .byTruncatingTail
            configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
                var attributes = attributes
                attributes.font = TranslationTheme.rounded(.preferredFont(forTextStyle: .subheadline))
                attributes.foregroundColor = textColor
                return attributes
            }
            configuration.imageColorTransformer = UIConfigurationColorTransformer { _ in textColor }
            button.configuration = configuration
            button.titleLabel?.numberOfLines = stacked ? 0 : 1
        }
        button.registerForTraitChanges([UITraitPreferredContentSizeCategory.self, UITraitVerticalSizeClass.self]) { (button: UIButton, _) in
            button.setNeedsUpdateConfiguration()
        }
        button.accessibilityLabel = mode.title
        button.addAction(UIAction { [weak self] _ in self?.openLanguagePicker(mode) }, for: .primaryActionTriggered)
    }

    func configureTable() {
        tableView.register(PhraseCell.self, forCellReuseIdentifier: PhraseCell.reuseIdentifier)
        tableView.register(ReadingCell.self, forCellReuseIdentifier: ReadingCell.reuseIdentifier)
        tableView.delegate = self
        tableView.allowsSelection = false
        tableView.backgroundColor = TranslationTheme.canvas
        tableView.separatorStyle = .none
        tableView.contentInset = UIEdgeInsets(top: 8, left: 0, bottom: 8, right: 0)
        tableView.keyboardDismissMode = .onDrag
        tableView.translatesAutoresizingMaskIntoConstraints = false

        dataSource = UITableViewDiffableDataSource(tableView: tableView) { [weak self] tableView, indexPath, id in
            let phrase = self?.viewModel.phrase(for: id)
            let isSpeaking = self?.viewModel.speaking == id
            let spokenWord = isSpeaking ? self?.viewModel.spokenWord : nil
            // A talk reads as paragraphs; a conversation as speech bubbles.
            if self?.viewModel.mode == .speech {
                let cell = tableView.dequeueReusableCell(withIdentifier: ReadingCell.reuseIdentifier, for: indexPath) as! ReadingCell
                if let phrase {
                    cell.configure(with: phrase, isSpeaking: isSpeaking, spokenWord: spokenWord,
                                   showsOriginal: self?.revealedOriginals.contains(id) == true)
                }
                cell.onCopy = { [weak self] text in self?.copy(text) }
                cell.onToggleOriginal = { [weak self] in self?.toggleOriginal(id) }
                cell.onTapSpokenParagraph = { [weak self] in self?.toggleFollowSpokenCaption(for: id) }
                cell.onTapCaptionStatus = { [weak self] in self?.toggleFollowSpokenCaptionFromLabel(for: id) }
                return cell
            }
            let cell = tableView.dequeueReusableCell(withIdentifier: PhraseCell.reuseIdentifier, for: indexPath) as! PhraseCell
            if let phrase {
                cell.configure(with: phrase, isSpeaking: isSpeaking, spokenWord: spokenWord)
            }
            cell.onCopy = { [weak self] text in self?.copy(text) }
            cell.onTapTranslation = { [weak self] in self?.toggleFollowSpokenCaption(for: id) }
            cell.onTapCaptionStatus = { [weak self] in self?.toggleFollowSpokenCaptionFromLabel(for: id) }
            return cell
        }
        dataSource.defaultRowAnimation = .fade
    }

    func configureNotice() {
        noticeView.isHidden = true
        noticeView.translatesAutoresizingMaskIntoConstraints = false
        noticeView.onDismiss = { [weak self] in self?.viewModel.dismissNotice() }
        noticeView.onAction = { [weak self] in
            guard let self, let action = self.viewModel.notice?.action else { return }
            switch action {
            case .openSystemSettings:
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            case .openAPIKeySettings:
                self.openAPIKeySettings()
            case .chooseSourceLanguage:
                self.openLanguagePicker(.source)
            }
        }
    }
}
