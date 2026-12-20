import Foundation
import TranslatorCore

extension CaptionFrame {
    /// What one Picture in Picture frame shows. Translations come first;
    /// speech still waiting for translation is kept to one small line.
    struct Content: Equatable {
        /// Oldest first.
        let captions: [Caption]
        /// The newest words not yet translated, or a note that translation is underway.
        let pendingLine: String?
        /// Shown while there are no captions yet.
        let emptyText: String

        var spokenWord: NSRange? { captions.first(where: \.isSpeaking)?.spokenWord }
    }
}

extension CaptionFrame.Content {
    /// Six captions cover the canvas even when each has only one line.
    private static let captionLimit = 6

    init(phrases: [Phrase], speaking: PhraseID?, spokenWord: NSRange?, emptyText: String) {
        var recent: [CaptionFrame.Caption] = []
        for phrase in phrases.reversed() {
            guard recent.count < Self.captionLimit else { break }
            if let caption = CaptionFrame.Caption(phrase: phrase, speaking: speaking, spokenWord: spokenWord) {
                recent.append(caption)
            }
        }
        let captions = Array(recent.reversed())
        self.init(captions: captions,
                  pendingLine: phrases.last.flatMap { Self.untranslatedWords(in: $0) },
                  emptyText: captions.isEmpty ? emptyText : "")
    }

    /// The newest phrase, while it has nothing to show in the target language.
    private static func untranslatedWords(in phrase: Phrase) -> String? {
        guard !phrase.showsOnlySource else { return nil }
        switch phrase.translation {
        case .none:
            return phrase.sourceText
        case .pending:
            return String(localized: "Translating…", bundle: .appLanguage)
        case .partial, .completed, .unavailable:
            return nil
        }
    }
}
