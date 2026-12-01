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
            case .original: String(localized: "Copy Original")
            case .translation: String(localized: "Copy Translation")
            case .both: String(localized: "Copy Both")
            }
        }

        var icon: String {
            switch self {
            case .original: "text.quote"
            case .translation: "doc.on.doc"
            case .both: "doc.on.clipboard"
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
