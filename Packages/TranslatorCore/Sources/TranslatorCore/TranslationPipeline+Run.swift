import Foundation

extension TranslationPipeline {
    /// Performs the request, reporting progress through `progress`, and
    /// returns the terminal update for the phrase.
    static func run(
        _ request: TranslationRequest,
        translator: any Translating,
        configuration: Configuration,
        progress: @escaping @Sendable (Update.Kind) -> Void
    ) async -> Update.Kind {
        var nextRequest = request
        if request.bidirectional, let first = request.sourceLanguage,
           let source = TranscriptLanguage.source(in: request.text, between: first, and: request.targetLanguage),
           let routed = request.fixedDirection(from: source.rawValue) {
            nextRequest = routed
        }
        var attempt = 1
        while true {
            let activeRequest = nextRequest
            progress(.pending)
            do {
                let timeout = configuration.pacing(for: request.mode).requestTimeout
                let (translation, language) = try await withTimeout(timeout) {
                    try await translate(
                        activeRequest, reportsDirection: request.bidirectional, using: translator, progress: progress
                    )
                }
                guard let target = activeRequest.destination(for: language) else {
                    return .unavailable(.outsideLanguagePair, error: nil)
                }
                let trimmed = translation.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmed.isEmpty {
                    return .unavailable(.unintelligible, error: nil)
                }
                if let routed = request.fixedDirection(from: language), let source = routed.sourceLanguage,
                   TranscriptLanguage.clearlyMatches(source, text: trimmed) {
                    nextRequest = routed
                    throw ServiceError.invalidResponse
                }
                return .completed(trimmed, language: language, targetLanguage: request.bidirectional ? target : nil)
            } catch {
                if Task.isCancelled { return .unavailable(.cancelled, error: nil) }
                let serviceError = error as? ServiceError
                switch serviceError {
                case .rateLimited, .quotaExceeded:
                    return .unavailable(.limitReached, error: serviceError)
                case .some(let failure) where failure.isTransient && attempt < configuration.maxAttempts:
                    attempt += 1
                    try? await Task.sleep(for: configuration.retryDelay)
                    if Task.isCancelled { return .unavailable(.cancelled, error: nil) }
                default:
                    // Includes timeouts: by then the phrase is stale, so do not retry.
                    return .unavailable(.failed, error: serviceError)
                }
            }
        }
    }

    /// One try: settles which way to translate, then streams the text.
    /// Returns the translation and the language it was spoken in. With
    /// `reportsDirection`, a direction known up front is reported as progress.
    private static func translate(
        _ request: TranslationRequest,
        reportsDirection: Bool,
        using translator: any Translating,
        progress: @Sendable (Update.Kind) -> Void
    ) async throws -> (translation: String, language: String?) {
        var request = request
        if request.bidirectional && !request.context.isEmpty {
            let code = try await detectLanguage(of: request, using: translator)
            guard let routed = request.fixedDirection(from: code) else { return ("", code) }
            request = routed
        }
        let selectedLanguage = request.bidirectional ? nil : request.sourceLanguage?.rawValue
        if reportsDirection, let selectedLanguage {
            progress(.language(selectedLanguage, targetLanguage: request.targetLanguage))
        }
        var language: String?
        var text = ""
        for try await update in translator.translate(request) {
            switch update {
            case .language(let code):
                guard selectedLanguage == nil else { break }
                language = code
                if !request.bidirectional {
                    progress(.language(code))
                } else if let target = request.destination(for: code) {
                    progress(.language(code, targetLanguage: target))
                }
            case .delta(let delta):
                text += delta
                if !request.bidirectional || request.destination(for: language) != nil {
                    progress(.partial(text))
                }
            case .usage:
                break
            case .completed(let translation, let finalLanguage):
                return (translation, selectedLanguage ?? finalLanguage ?? language)
            }
        }
        try Task.checkCancellation()
        throw ServiceError.invalidResponse
    }

    /// Resolve an uncertain language from the current transcript before sending
    /// any conversation history. The service streams the language code first.
    private static func detectLanguage(of request: TranslationRequest, using translator: any Translating) async throws -> String? {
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
