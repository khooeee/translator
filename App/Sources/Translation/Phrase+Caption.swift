import Foundation
import TranslatorCore

extension Phrase {
    /// The caption is the original alone: it is already in the target
    /// language, or in neither language of a two-way pair.
    var showsOnlySource: Bool {
        isSpokenInTargetLanguage || translation == .unavailable(.outsideLanguagePair)
    }

    /// The source language code, unless it could not be determined.
    var knownLanguageCode: String? {
        languageCode == "und" ? nil : languageCode
    }

    /// The source language's name in the reader's language, when known.
    var languageName: String? {
        knownLanguageCode.map { AppLanguage.current.locale.localizedString(forLanguageCode: $0) ?? $0 }
    }
}
