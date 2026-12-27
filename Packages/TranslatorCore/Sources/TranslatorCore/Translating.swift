public enum TranslationUpdate: Sendable, Equatable {
    case language(String)
    /// More translated text; append it to what came before.
    case delta(String)
    /// Tokens billed for the request, when the provider reports them.
    case usage(promptTokens: Int, completionTokens: Int, model: String?)
    case completed(translation: String, language: String?)
}

public protocol Translating: Sendable {
    /// Streams one translation. Cancelling the consumer cancels the request.
    func translate(_ request: TranslationRequest) -> AsyncThrowingStream<TranslationUpdate, Error>
}
