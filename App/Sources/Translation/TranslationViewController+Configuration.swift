import TranslatorCore
import UIKit

extension TranslationViewController {
    func configureNavigationItems() {
        let titleFont = TranslationTheme.rounded(.systemFont(ofSize: 19, weight: .bold))
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.titleTextAttributes = [
            .font: titleFont,
            .foregroundColor: TranslationTheme.accent,
        ]
        configureFileTitle(font: titleFont)
        navigationItem.standardAppearance = appearance
        navigationItem.scrollEdgeAppearance = appearance
        // The title shows the open file's name; screens pushed from here go back to the app.
        navigationItem.backButtonTitle = String(localized: "Translator", bundle: .appLanguage)

        func action(_ title: String, icon: String, _ handler: @escaping (TranslationViewController) -> Void) -> UIAction {
            UIAction(title: title, image: UIImage(systemName: icon)) { [weak self] _ in
                if let self { handler(self) }
            }
        }

        let conversation = UIMenu(options: .displayInline, children: [
            action(String(localized: "New", bundle: .appLanguage), icon: "doc.badge.plus") { $0.startNewFile() },
            action(String(localized: "Open…", bundle: .appLanguage), icon: "folder") { $0.openLibrary() },
            action(String(localized: "Save", bundle: .appLanguage), icon: "square.and.arrow.down") { $0.saveCurrentFile() },
            action(String(localized: "Save As…", bundle: .appLanguage), icon: "square.and.arrow.down.on.square") { $0.saveAsNewFile() },
        ])
        let copyActions = TranslationViewModel.TranscriptContent.allCases.map { content in
            action(content.copyTitle, icon: content.icon) { $0.copy($0.viewModel.transcript(content)) }
        }
        let copy = UIMenu(title: String(localized: "Copy", bundle: .appLanguage), image: UIImage(systemName: "doc.on.doc"), children: copyActions)
        let audio = AudioRouteMenu.make(router: audioRouter) { [weak self] in
            self?.routePicker.present()
        }
        routePicker.onDismiss = { [audioRouter] in audioRouter.outputPicked() }
        let settings = UIMenu(title: String(localized: "Settings", bundle: .appLanguage), image: UIImage(systemName: "gearshape"), children: [
            action(LanguagePickerViewController.Mode.app.title, icon: "globe") { $0.openLanguagePicker(.app) },
            action(String(localized: "Inworld API Key", bundle: .appLanguage), icon: "key") { $0.openAPIKeySettings() },
            action(String(localized: "Model", bundle: .appLanguage), icon: "cpu") { $0.openModelSettings() },
            action(String(localized: "Speed", bundle: .appLanguage), icon: "speedometer") { $0.openSpeedSettings() },
            action(String(localized: "Theme", bundle: .appLanguage), icon: "paintpalette") { $0.openThemeSettings() },
            action(String(localized: "Voice", bundle: .appLanguage), icon: "waveform") { $0.openVoiceSettings() },
        ])
        let summarize = action(String(localized: "Summarize", bundle: .appLanguage), icon: "text.alignleft") { $0.openSummary() }
        let viewSummary = action(String(localized: "View Summary", bundle: .appLanguage), icon: "doc.text") { controller in
            guard let summary = controller.viewModel.summary else { return }
            SummaryViewController(summary: summary).presentSheet(from: controller)
        }
        let savedSummary = UIDeferredMenuElement.uncached { [weak self] completion in
            completion(self?.viewModel.summary == nil ? [] : [viewSummary])
        }
        let menu = UIMenu(children: [conversation, copy, summarize, savedSummary, audio, settings])
        let more = UIBarButtonItem(image: UIImage(systemName: "ellipsis.circle"), menu: menu)
        more.preferredMenuElementOrder = .fixed
        more.accessibilityLabel = String(localized: "More", bundle: .appLanguage)
        navigationItem.rightBarButtonItem = more

        // Captions float in Picture in Picture automatically while a session runs.
        pictureInPicture?.onStateChanged = { [weak self] in self?.updatePictureInPictureSource() }
    }

    private func configureFileTitle(font: UIFont) {
        var configuration = UIButton.Configuration.plain()
        Self.addChevron(to: &configuration)
        configuration.contentInsets = .zero
        configuration.baseForegroundColor = TranslationTheme.accent
        configuration.titleAlignment = .center
        configuration.titleLineBreakMode = .byTruncatingTail
        configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
            var attributes = attributes
            attributes.font = font
            return attributes
        }
        configuration.subtitleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
            var attributes = attributes
            attributes.font = TranslationTheme.rounded(.systemFont(ofSize: 13, weight: .medium))
            attributes.foregroundColor = TranslationTheme.secondaryText
            return attributes
        }
        fileTitleButton.configuration = configuration
        fileTitleButton.accessibilityHint = String(localized: "Shows the full name and file details.", bundle: .appLanguage)
        fileTitleButton.addAction(UIAction { [weak self] _ in self?.showFileInfo() }, for: .primaryActionTriggered)
    }

    func configureHeader() {
        configureLanguageButton(sourceButton, mode: .source)
        configureLanguageButton(targetButton, mode: .target)

        var configuration = UIButton.Configuration.plain()
        Self.addChevron(to: &configuration)
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8)
        configuration.titleLineBreakMode = .byTruncatingTail
        compactLanguageButton.configuration = configuration
        compactLanguageButton.accessibilityLabel = String(localized: "Languages", bundle: .appLanguage)
        compactLanguageButton.showsMenuAsPrimaryAction = true
        compactLanguageButton.menu = UIMenu(children: [
            UIAction(title: LanguagePickerViewController.Mode.source.title) { [weak self] _ in self?.openLanguagePicker(.source) },
            UIAction(title: LanguagePickerViewController.Mode.target.title) { [weak self] _ in self?.openLanguagePicker(.target) },
        ])
    }

    func openLanguagePicker(_ mode: LanguagePickerViewController.Mode) {
        guard mode == .app || viewModel.canChangeLanguages else { return }
        let current = switch mode {
        case .app: AppLanguage.current.selection
        case .source: viewModel.sourceLanguage
        case .target: viewModel.targetLanguage
        }
        let picker = LanguagePickerViewController(mode: mode, current: current) { [weak self] language in
            switch mode {
            case .app:
                AppLanguage.select(language)
                self?.onAppLanguageChanged()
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
        var configuration = TranslationTheme.pill(fill: fill, foreground: TranslationTheme.accent)
        configuration.buttonSize = .small
        configuration.titleLineBreakMode = .byTruncatingTail
        Self.addChevron(to: &configuration)
        button.configuration = configuration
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

    /// A trailing chevron for titles that reveal more information.
    private static func addChevron(to configuration: inout UIButton.Configuration) {
        configuration.image = UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold))
        configuration.imagePlacement = .trailing
        configuration.imagePadding = 6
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
                cell.onTapActiveParagraph = { [weak self] in self?.toggleFollowSpokenCaption(for: id) }
                return cell
            }
            let cell = tableView.dequeueReusableCell(withIdentifier: PhraseCell.reuseIdentifier, for: indexPath) as! PhraseCell
            if let phrase {
                cell.configure(with: phrase, isSpeaking: isSpeaking, spokenWord: spokenWord)
            }
            cell.onCopy = { [weak self] text in self?.copy(text) }
            cell.onTapActiveBubble = { [weak self] in self?.toggleFollowSpokenCaption(for: id) }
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
