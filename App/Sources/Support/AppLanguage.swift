import Foundation
import Synchronization
import TranslatorCore

/// The interface language is independent of both languages in a conversation.
/// With no override, iOS selects the best supported language for the user.
struct AppLanguage: Sendable {
    let selection: TranslationLanguage?
    let bundle: Bundle
    let locale: Locale

    var isRightToLeft: Bool {
        locale.language.characterDirection == .rightToLeft
    }

    private static let key = "AppLanguage"
    private static let storage = Mutex(AppLanguage(
        selection: UserDefaults.standard.string(forKey: key).flatMap(TranslationLanguage.init(rawValue:))
    ))

    static var current: AppLanguage {
        storage.withLock { $0 }
    }

    @MainActor
    static func select(_ language: TranslationLanguage?) {
        UserDefaults.standard.set(language?.rawValue, forKey: key)
        let updated = AppLanguage(selection: language)
        storage.withLock { $0 = updated }
    }

    private init(selection: TranslationLanguage?) {
        self.selection = selection
        guard let selection else {
            bundle = .main
            locale = .autoupdatingCurrent
            return
        }

        let identifier = selection.localizationIdentifier
        let url = Bundle.main.url(forResource: identifier, withExtension: "lproj")
        bundle = url.flatMap(Bundle.init(url:)) ?? .main
        locale = Locale(identifier: identifier)
    }
}
