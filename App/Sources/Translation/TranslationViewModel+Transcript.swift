import Foundation
import TranslatorCore

extension TranslationViewModel {
    /// The whole conversation as text, for copying.
    func transcript(_ content: TranscriptContent) -> String {
        phrases
            .filter { $0.sourceState != .provisional }
            .compactMap { phrase in
                switch content {
                case .original: phrase.sourceText
                case .translation: phrase.isSpokenInTargetLanguage ? nil : phrase.translatedText
                case .both: Self.text(for: phrase)
                }
            }
            .joined(separator: "\n\n")
    }

    static func text(for phrase: Phrase) -> String {
        guard let translation = phrase.translatedText, !phrase.isSpokenInTargetLanguage else { return phrase.sourceText }
        return "\(phrase.sourceText)\n\(translation)"
    }
}
