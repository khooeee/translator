import Foundation
import TranslatorCore

extension TranslationViewModel {
    /// What to copy from captions.
    enum TranscriptContent: CaseIterable {
        case original
        case translation
        case both

        var copyTitle: String {
            switch self {
            case .original: String(localized: "Original", bundle: .appLanguage)
            case .translation: String(localized: "Translation", bundle: .appLanguage)
            case .both: String(localized: "Both", bundle: .appLanguage)
            }
        }

        var icon: String {
            switch self {
            case .original: "quote.bubble"
            case .translation: "translate"
            case .both: "bubble.left.and.bubble.right"
            }
        }

        /// This content of one phrase. Nil when there is no translation to copy.
        func text(for phrase: Phrase) -> String? {
            switch self {
            case .original: phrase.sourceText
            case .translation: phrase.distinctTranslation
            case .both: phrase.distinctTranslation.map { "\(phrase.sourceText)\n\($0)" } ?? phrase.sourceText
            }
        }
    }

    /// The whole conversation as text, for copying.
    func transcript(_ content: TranscriptContent) -> String {
        phrases
            .filter { $0.sourceState != .provisional }
            .compactMap(content.text(for:))
            .joined(separator: "\n\n")
    }
}
