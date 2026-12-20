import TranslatorCore

/// What one half of Face to Face shows for a phrase, in that half's language:
/// the reader's own words as spoken, or the other person's words translated.
/// Words whose language isn't known yet, or that have no translation, show
/// as spoken in both halves.
struct FaceToFaceCaption: Equatable {
    enum Speaker {
        /// Spoken in this half's language.
        case reader
        /// Spoken in the other half's language and translated into this one.
        case other
        /// Not known yet, or in neither language.
        case unknown
    }

    enum Style {
        /// Still being spoken, or its language isn't known yet.
        case live
        /// Waiting for the translation's first words.
        case pending
        /// A translation still arriving.
        case partial
        case settled
        /// Words this half's reader may not understand.
        case muted
    }

    let speaker: Speaker
    let text: String
    let style: Style
    /// The language VoiceOver reads the text in.
    let languageCode: String?

    init(phrase: Phrase, language: TranslationLanguage?) {
        let isLive = phrase.sourceState == .provisional
        if let language, language.matches(phrase.languageCode) {
            self.init(speaker: .reader, text: phrase.sourceText, style: isLive ? .live : .settled,
                      languageCode: phrase.knownLanguageCode)
            return
        }
        if let language, !isLive, phrase.targetLanguage == language {
            let code = language.rawValue
            switch phrase.translation {
            // Until the source language is known, the translation may go the other way.
            case .pending where phrase.knownLanguageCode != nil:
                self.init(speaker: .other, text: "…", style: .pending, languageCode: nil)
                return
            case .partial(let text):
                self.init(speaker: .other, text: text, style: .partial, languageCode: code)
                return
            case .completed(let text):
                self.init(speaker: .other, text: text, style: .settled, languageCode: code)
                return
            default:
                break
            }
        }
        // Stays large while its language may still be found, so it doesn't shrink and grow back.
        self.init(speaker: .unknown, text: phrase.sourceText, style: phrase.isSettled ? .muted : .live,
                  languageCode: phrase.knownLanguageCode)
    }

    private init(speaker: Speaker, text: String, style: Style, languageCode: String?) {
        self.speaker = speaker
        self.text = text
        self.style = style
        self.languageCode = languageCode
    }
}
