extension TranslationPipeline {
    /// Resolve an uncertain language from the current transcript before sending
    /// any conversation history. The service streams the language code first.
    static func detectLanguage(of request: TranslationRequest, using translator: any Translating) async throws -> String? {
        let currentPhrase = TranslationRequest(
            text: request.text,
            context: [],
            sourceLanguage: request.sourceLanguage,
            targetLanguage: request.targetLanguage,
            bidirectional: request.bidirectional,
            mode: request.mode
        )
        for try await update in translator.translate(currentPhrase) {
            switch update {
            case .language(let code), .completed(_, let code?): return code
            case .completed: return nil
            default: continue
            }
        }
        try Task.checkCancellation()
        throw ServiceError.invalidResponse
    }
}
