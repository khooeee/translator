import TranslatorCore
import UIKit

/// The From and To buttons and the language lists they open.
extension TranslationViewController {
    func configureLanguageButtons() {
        configureLanguageButton(sourceButton, mode: .source)
        configureLanguageButton(targetButton, mode: .target)

        var configuration = UIButton.Configuration.plain()
        configuration.addChevron()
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

    private func configureLanguageButton(_ button: UIButton, mode: LanguagePickerViewController.Mode) {
        let fill = mode == .source ? TranslationTheme.original : TranslationTheme.translated
        var configuration = TranslationTheme.pill(fill: fill, foreground: TranslationTheme.accent)
        configuration.buttonSize = .small
        configuration.titleLineBreakMode = .byTruncatingTail
        configuration.addChevron()
        button.configuration = configuration
        button.titleLabel?.adjustsFontSizeToFitWidth = true
        button.titleLabel?.minimumScaleFactor = 0.6
        button.configurationUpdateHandler = { button in
            guard var configuration = button.configuration else { return }
            let textColor = button.isEnabled ? TranslationTheme.accent : TranslationTheme.secondaryText
            let stacked = Self.stacksLanguagePickers(in: button.traitCollection)
            configuration.titleLineBreakMode = stacked ? .byWordWrapping : .byTruncatingTail
            configuration.titleTextAttributesTransformer = .font(
                TranslationTheme.rounded(.preferredFont(forTextStyle: .subheadline)), color: textColor
            )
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

    func renderLanguages() {
        let canChange = viewModel.canChangeLanguages
        sourceButton.isEnabled = canChange
        targetButton.isEnabled = canChange
        let source = sourceLanguageName
        sourceButton.configuration?.title = String(localized: "From · \(source)", bundle: .appLanguage)
        sourceButton.accessibilityValue = source
        let target = viewModel.targetLanguage.displayName
        targetButton.configuration?.title = String(localized: "To · \(target)", bundle: .appLanguage)
        targetButton.accessibilityValue = target
        compactLanguageButton.configuration?.title = String(localized: "\(source) → \(target)", bundle: .appLanguage)
        compactLanguageButton.accessibilityValue = String(localized: "From \(source), to \(target)", bundle: .appLanguage)
        renderTitle()
        if isFaceToFaceShown { faceToFaceView.renderLanguages() }
    }

    /// The languages of the current mode, such as “Chinese ↔ English” in Converse.
    var languagePairTitle: String {
        let source = sourceLanguageName
        let target = viewModel.targetLanguage.displayName
        return viewModel.mode == .conversation
            ? String(localized: "\(source) ↔ \(target)", bundle: .appLanguage)
            : String(localized: "\(source) → \(target)", bundle: .appLanguage)
    }

    private var sourceLanguageName: String {
        viewModel.sourceLanguage?.displayName ?? LanguagePickerViewController.autoDetectTitle
    }
}
