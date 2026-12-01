import TranslatorCore

extension TranslationUnavailableReason {
    /// Shown in place of the translation.
    var captionText: String {
        switch self {
        case .failed: String(localized: "Couldn't translate this phrase.")
        case .skipped: String(localized: "Skipped to keep up with the conversation.")
        case .cancelled: String(localized: "Stopped before it was translated.")
        case .unintelligible: String(localized: "No words to translate.")
        case .outsideLanguagePair: String(localized: "Neither selected language was recognized.")
        case .limitReached: String(localized: "Not translated: Inworld usage limit.")
        }
    }
}
