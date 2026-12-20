import TranslatorCore

extension TranslationUnavailableReason {
    /// Shown in place of the translation.
    var captionText: String {
        switch self {
        case .failed: String(localized: "Couldn't translate this phrase.", bundle: .appLanguage)
        case .skipped: String(localized: "Skipped to keep up with the conversation.", bundle: .appLanguage)
        case .cancelled: String(localized: "Stopped before it was translated.", bundle: .appLanguage)
        case .unintelligible: String(localized: "No words to translate.", bundle: .appLanguage)
        case .outsideLanguagePair: String(localized: "Neither selected language was recognized.", bundle: .appLanguage)
        case .limitReached: String(localized: "Not translated: Inworld usage limit.", bundle: .appLanguage)
        }
    }
}
