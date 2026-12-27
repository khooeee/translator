import UIKit

extension AppEnvironment {
    /// Shows a settings screen over, or on top of, the translation screen.
    func open(_ screen: SettingsScreen, from navigation: UINavigationController) {
        switch screen {
        case .apiKey:
            let keyScreen = APIKeyViewController(store: keyStore, baseURL: baseURL) { [viewModel] in
                viewModel.apiKeyChanged()
            }
            navigation.present(UINavigationController(rootViewController: keyScreen), animated: true)
        case .model:
            navigation.pushViewController(
                TranslationModelViewController(client: client, preference: translationModel), animated: true
            )
        case .speed:
            navigation.pushViewController(SpeechSpeedViewController(preference: speechSpeed), animated: true)
        case .theme:
            navigation.pushViewController(ThemePickerViewController(preference: theme), animated: true)
        case .voice:
            let settings = VoiceSettingsViewController(
                client: client,
                preference: speechVoice,
                source: viewModel.sourceLanguage,
                target: viewModel.targetLanguage
            ) { [viewModel] in
                viewModel.status == .idle
            }
            navigation.pushViewController(settings, animated: true)
        }
    }
}
