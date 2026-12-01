import Foundation
import TranslatorCore

/// A finished Spanish caption with its English translation.
func caption(_ source: String, translation: String) -> Phrase {
    Phrase(
        id: PhraseID(1),
        sourceText: source,
        sourceState: .final,
        translation: .completed(translation),
        languageCode: "es",
        targetLanguage: .english,
        timing: PhraseTiming(startedAt: Date(timeIntervalSince1970: 1_800_000_000))
    )
}
