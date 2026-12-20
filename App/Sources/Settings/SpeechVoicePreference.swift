import Foundation
import TranslatorCore

@MainActor
struct SpeechVoicePreference {
    let defaults: UserDefaults

    // Keep the original voice setting as the default for every language.
    private static let defaultKey = "SpokenTranslationVoiceID"

    private func key(for language: TranslationLanguage?) -> String {
        guard let language else { return Self.defaultKey }
        return "\(Self.defaultKey).\(language.rawValue)"
    }

    var defaultID: InworldClient.Voice.ID {
        defaults.string(forKey: Self.defaultKey) ?? InworldClient.Configuration.defaultTTSVoice
    }

    /// A language with no selection follows future changes to Default Voice.
    func selection(for language: TranslationLanguage?) -> InworldClient.Voice.ID? {
        guard let language else { return defaultID }
        return defaults.string(forKey: key(for: language))
    }

    func id(for language: TargetLanguage) -> InworldClient.Voice.ID {
        selection(for: language) ?? defaultID
    }

    func select(_ id: InworldClient.Voice.ID?, for language: TranslationLanguage?) {
        defaults.set(id, forKey: key(for: language))
    }
}
