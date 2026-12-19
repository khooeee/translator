import Foundation
import TranslatorCore

extension TranslationViewModel {
    /// A file keeps the mode its captions were made in. Until it has
    /// captions, either mode can start; New frees the choice again.
    var lockedMode: ListeningMode? {
        phrases.isEmpty ? nil : mode
    }

    func setSpeaksTranslations(_ enabled: Bool) {
        guard enabled != speaksTranslations else { return }
        speaksTranslations = enabled
        defaults.set(enabled, forKey: Self.speaksTranslationsKey)
        onSpeaksTranslationsChanged?(enabled)
        Task { [session] in await session.setSpeaksTranslations(enabled) }
    }

    func jumpToLatestSpeech() {
        guard canJumpToLatestSpeech else { return }
        isJumpingToLatestSpeech = true
        onSpeechQueueChanged?()
        Task { [session] in await session.jumpToLatestSpeech() }
    }

    func setSourceLanguage(_ language: TranslationLanguage?) {
        guard canChangeLanguages, sourceLanguage != language else { return }
        sourceLanguage = language
        defaults.set(language?.rawValue, forKey: Self.sourceLanguageKey)
        languagesChanged()
    }

    func setTargetLanguage(_ language: TargetLanguage) {
        guard canChangeLanguages, targetLanguage != language else { return }
        targetLanguage = language
        defaults.set(language.rawValue, forKey: Self.targetLanguageKey)
        languagesChanged()
    }

    func languagesChanged() {
        // The notice asking for two languages is done once there are two.
        if notice?.action == .chooseSourceLanguage, canConverse {
            show(nil)
        }
        onLanguagesChanged?()
    }
}
