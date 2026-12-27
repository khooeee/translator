/// One spoken phrase: the recognized source text and its translation.
public struct Phrase: Identifiable, Sendable, Equatable {
    public enum SourceState: Sendable, Equatable {
        /// Still being spoken; the text is replaced as recognition improves.
        case provisional
        /// The recognizer committed this text.
        case final
        /// Committed from the last provisional text because the connection or
        /// the session ended before the recognizer finalized the turn.
        case interrupted
    }

    public enum Translation: Sendable, Equatable {
        /// Not requested yet; the source is still provisional.
        case none
        /// Requested, no text yet.
        case pending
        /// Text received so far; more is coming.
        case partial(String)
        case completed(String)
        case unavailable(TranslationUnavailableReason)
    }

    public let id: PhraseID
    public var sourceText: String
    public var sourceState: SourceState
    public var translation: Translation
    /// Selected or detected ISO 639 code of the source language.
    public var languageCode: String?
    public internal(set) var targetLanguage: TargetLanguage
    public var timing: PhraseTiming

    public init(
        id: PhraseID,
        sourceText: String,
        sourceState: SourceState = .provisional,
        translation: Translation = .none,
        languageCode: String? = nil,
        targetLanguage: TargetLanguage = .english,
        timing: PhraseTiming
    ) {
        self.id = id
        self.sourceText = sourceText
        self.sourceState = sourceState
        self.translation = translation
        self.languageCode = languageCode
        self.targetLanguage = targetLanguage
        self.timing = timing
    }

    /// The finished translation, if there is one.
    public var translatedText: String? {
        if case .completed(let text) = translation { return text }
        return nil
    }

    /// The finished translation for consumers that expect English.
    public var english: String? {
        targetLanguage == .english ? translatedText : nil
    }

    /// True when the translation would repeat the source.
    public var isSpokenInTargetLanguage: Bool {
        targetLanguage.matches(languageCode)
    }

    /// The finished translation, unless it would only repeat the source.
    public var distinctTranslation: String? {
        isSpokenInTargetLanguage ? nil : translatedText
    }

    /// True once neither the source nor the translation can change again.
    public var isSettled: Bool {
        switch translation {
        case .completed, .unavailable: return true
        case .none, .pending, .partial: return false
        }
    }
}
