import TranslatorCore
import UIKit

/// The title and the ⋯ menu.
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
        ] + SettingsScreen.allCases.map { screen in
            action(screen.title, icon: screen.icon) { $0.openSettings(screen) }
        })
        let menu = UIMenu(children: [conversation, copy, audio, settings])
        let more = UIBarButtonItem(image: UIImage(systemName: "ellipsis.circle"), menu: menu)
        more.preferredMenuElementOrder = .fixed
        more.accessibilityLabel = String(localized: "More", bundle: .appLanguage)
        navigationItem.rightBarButtonItem = more

        // Captions float in Picture in Picture automatically while a session runs.
        pictureInPicture?.onStateChanged = { [weak self] in self?.updatePictureInPictureSource() }
    }

    private func configureFileTitle(font: UIFont) {
        var configuration = UIButton.Configuration.plain()
        configuration.addChevron()
        configuration.contentInsets = .zero
        configuration.baseForegroundColor = TranslationTheme.accent
        configuration.titleAlignment = .center
        configuration.titleLineBreakMode = .byTruncatingTail
        configuration.titleTextAttributesTransformer = .font(font)
        configuration.subtitleTextAttributesTransformer = .font(
            TranslationTheme.rounded(.systemFont(ofSize: 13, weight: .medium)), color: TranslationTheme.secondaryText
        )
        fileTitleButton.configuration = configuration
        fileTitleButton.accessibilityHint = String(localized: "Shows the full name and file details.", bundle: .appLanguage)
        fileTitleButton.addAction(UIAction { [weak self] _ in self?.showFileInfo() }, for: .primaryActionTriggered)
    }
}
