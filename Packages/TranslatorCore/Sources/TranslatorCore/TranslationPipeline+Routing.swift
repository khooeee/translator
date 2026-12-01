extension TranslationPipeline {
    /// Resolve an uncertain language from the current transcript before sending
    /// any conversation history. The service streams the language code first.
    static func detectLanguage(of request: TranslationRequest, using translator: any Translating) async throws -> String? {
        for try await update in translator.translate(request.with(context: [])) {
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
