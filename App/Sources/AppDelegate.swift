import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private var environment: AppEnvironment?
    private var translation: TranslationViewController?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let environment = AppEnvironment()
        self.environment = environment
        environment.viewModel.restoreAutosavedConversation()

        let window = UIWindow(windowScene: windowScene)
        window.traitOverrides[ThemePreset.self] = environment.theme.selected
        window.tintColor = TranslationTheme.accent
        self.window = window
        installScreens()
        window.makeKeyAndVisible()

        if let mode = environment.autoStart {
            environment.viewModel.start(mode)
        }
    }

    /// Refresh all labels and menus together without restarting the audio session
    /// or replacing the open conversation.
    private func installScreens() {
        guard let window, let environment else { return }
        let language = AppLanguage.current
        window.traitOverrides.layoutDirection = language.isRightToLeft ? .rightToLeft : .leftToRight
        window.semanticContentAttribute = language.isRightToLeft ? .forceRightToLeft : .forceLeftToRight
        window.accessibilityLanguage = language.locale.identifier

        let navigation = OrientationFollowingNavigationController()
        let translation = TranslationViewController(
            viewModel: environment.viewModel,
            audioRouter: environment.audioRouter,
            client: environment.client
        ) { [weak self] in
            self?.installScreens()
            UIAccessibility.post(notification: .screenChanged, argument: nil)
        } openAPIKeySettings: { [weak navigation] in
            let keyScreen = APIKeyViewController(store: environment.keyStore, baseURL: environment.baseURL) {
                environment.viewModel.apiKeyChanged()
            }
            navigation?.present(UINavigationController(rootViewController: keyScreen), animated: true)
        } openModelSettings: { [weak navigation] in
            let preference = environment.translationModel
            let picker = ModelPickerViewController(
                preference: preference,
                selectedID: preference.id,
                catalog: { try await environment.client.listModels() },
                onSelect: { preference.select($0.id) }
            )
            navigation?.pushViewController(picker, animated: true)
        } openVoiceSettings: { [weak navigation] in
            let settings = VoiceSettingsViewController(
                client: environment.client,
                preference: environment.speechVoice,
                source: environment.viewModel.sourceLanguage,
                target: environment.viewModel.targetLanguage
            ) {
                environment.viewModel.status == .idle
            }
            navigation?.pushViewController(settings, animated: true)
        } openSpeedSettings: { [weak navigation] in
            let speed = SpeechSpeedViewController(preference: environment.speechSpeed)
            navigation?.pushViewController(speed, animated: true)
        } openThemeSettings: { [weak navigation] in
            let picker = ThemePickerViewController(preference: environment.theme)
            navigation?.pushViewController(picker, animated: true)
        }
        if let previous = self.translation {
            translation.restoreReadingPosition(from: previous)
        }
        navigation.viewControllers = [translation]
        navigation.navigationBar.prefersLargeTitles = false
        self.translation = translation
        window.rootViewController = navigation
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        // Coming back to the app brings the captions inline; close the floating window.
        translation?.pictureInPicture?.stop()
    }

    func sceneWillResignActive(_ scene: UIScene) {
        environment?.viewModel.persistAutosave()
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        environment?.viewModel.persistAutosave()
    }
}
