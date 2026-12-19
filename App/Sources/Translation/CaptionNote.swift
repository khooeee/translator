import TranslatorCore
import UIKit

/// The small status line above a caption, such as “Listening… · Speaking”.
@MainActor
enum CaptionNote {
    /// Shows `notes`, then whether the phrase was cut off or is being spoken.
    static func show(_ notes: [String], for phrase: Phrase, isSpeaking: Bool, on label: UILabel) {
        var notes = notes
        if phrase.sourceState == .interrupted {
            notes.append(String(localized: "cut off", bundle: .appLanguage))
        }
        if isSpeaking {
            notes.append(String(localized: "Speaking", bundle: .appLanguage))
        }
        label.text = notes.joined(separator: " · ")
        label.isHidden = notes.isEmpty
        label.textColor = isSpeaking ? TranslationTheme.accent : TranslationTheme.secondaryText
    }
}
