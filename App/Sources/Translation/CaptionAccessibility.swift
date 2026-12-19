import TranslatorCore
import UIKit

/// What VoiceOver reads and offers for a caption.
@MainActor
enum CaptionAccessibility {
    /// Text that VoiceOver reads in `language`, when one is given.
    static func text(_ string: String, language: String?) -> NSAttributedString {
        NSAttributedString(string: string, attributes: language.map { [.accessibilitySpeechLanguage: $0] } ?? [:])
    }

    /// Copy actions, since VoiceOver has no long-press menu.
    static func copyActions(for phrase: Phrase, copy: @escaping (String) -> Void) -> [UIAccessibilityCustomAction] {
        var actions: [UIAccessibilityCustomAction] = []
        if let translation = phrase.distinctTranslation {
            actions.append(UIAccessibilityCustomAction(name: String(localized: "Copy Translation", bundle: .appLanguage)) { _ in
                copy(translation)
                return true
            })
        }
        let source = phrase.sourceText
        actions.append(UIAccessibilityCustomAction(name: String(localized: "Copy original", bundle: .appLanguage)) { _ in
            copy(source)
            return true
        })
        return actions
    }
}
