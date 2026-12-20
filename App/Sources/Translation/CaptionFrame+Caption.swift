import Foundation
import TranslatorCore

extension CaptionFrame {
    /// One phrase as Picture in Picture shows it: its translation, or the
    /// original when that is already in the target language or could not be
    /// translated. Originals never appear beneath translations.
    struct Caption: Equatable {
        let text: String
        /// An original shown, smaller and grey, because its translation is unavailable.
        let isFallback: Bool
        let isSpeaking: Bool
        let spokenWord: NSRange?
    }
}

extension CaptionFrame.Caption {
    /// Nil while the phrase has no words to show in the target language yet.
    init?(phrase: Phrase, speaking: PhraseID?, spokenWord: NSRange?) {
        let isSpeaking = phrase.id == speaking
        let text: String
        var isFallback = false
        var word: NSRange?
        if phrase.showsOnlySource {
            text = phrase.sourceText
        } else {
            switch phrase.translation {
            case .partial(let partial):
                text = partial
            case .completed(let translation):
                text = translation
                word = isSpeaking ? spokenWord : nil
            case .unavailable:
                text = phrase.sourceText
                isFallback = true
            case .none, .pending:
                return nil
            }
        }
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        self.init(text: text, isFallback: isFallback, isSpeaking: isSpeaking, spokenWord: word)
    }
}
