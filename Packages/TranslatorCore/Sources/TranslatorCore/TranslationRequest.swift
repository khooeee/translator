public struct TranslationContextItem: Sendable, Equatable, Encodable {
    public let source: String
    public let translation: String?

    public init(source: String, translation: String?) {
        self.source = source
        self.translation = translation
    }
}

public struct TranslationRequest: Sendable, Equatable {
    public let text: String
    /// Earlier phrases of the conversation, oldest first.
    public let context: [TranslationContextItem]
    /// The selected source language, or the first member of the two-way pair.
    public let sourceLanguage: TranslationLanguage?
    public let targetLanguage: TargetLanguage
    public let bidirectional: Bool
    /// Speech mode: a segment of one continuous talk.
    public let mode: ListeningMode

    public init(
        text: String,
        context: [TranslationContextItem],
        sourceLanguage: TranslationLanguage? = nil,
        targetLanguage: TargetLanguage = .english,
        bidirectional: Bool = false,
        mode: ListeningMode = .conversation
    ) {
        self.text = text
        self.context = context
        self.sourceLanguage = sourceLanguage
        self.targetLanguage = targetLanguage
        self.bidirectional = bidirectional && sourceLanguage != nil && sourceLanguage != targetLanguage
        self.mode = mode
    }

    /// The same request with different conversation history.
    func with(context: [TranslationContextItem]) -> TranslationRequest {
        TranslationRequest(
            text: text,
            context: context,
            sourceLanguage: sourceLanguage,
            targetLanguage: targetLanguage,
            bidirectional: bidirectional,
            mode: mode
        )
    }

    /// Resolves a two-way phrase's destination from its detected source.
    func destination(for languageCode: String?) -> TargetLanguage? {
        guard bidirectional, let sourceLanguage else { return targetLanguage }
        if sourceLanguage.matches(languageCode) { return targetLanguage }
        if targetLanguage.matches(languageCode) { return sourceLanguage }
        return nil
    }

    func fixedDirection(from languageCode: String?) -> TranslationRequest? {
        guard bidirectional, let sourceLanguage, let destination = destination(for: languageCode) else { return nil }
        let source = destination == targetLanguage ? sourceLanguage : targetLanguage
        return TranslationRequest(text: text, context: context, sourceLanguage: source, targetLanguage: destination, mode: mode)
    }
}
