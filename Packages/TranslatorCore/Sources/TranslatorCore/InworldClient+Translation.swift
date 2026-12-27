import Foundation

extension InworldClient {
    public func translate(_ request: TranslationRequest) -> AsyncThrowingStream<TranslationUpdate, Error> {
        .producing(mapError: Self.normalize) { yield in
            try await self.runTranslation(request, yield: yield)
        }
    }

    func runTranslation(
        _ translation: TranslationRequest,
        yield: @Sendable (TranslationUpdate) -> Void
    ) async throws {
        let model = await selectedTranslationModel() ?? configuration.translationModel
        let body = ChatRequest(
            model: model,
            models: configuration.translationFallbackModels.isEmpty ? nil : configuration.translationFallbackModels,
            messages: TranslationPrompt.messages(for: translation),
            stream: true,
            temperature: 0,
            maxTokens: TranslationPrompt.maxOutputTokens(for: translation.text),
            reasoningEffort: configuration.translationReasoningEffort
        )
        let bytes = try await post(body, to: configuration.chatCompletionsURL, accept: "text/event-stream")

        var parser = TranslationReplyParser()
        var languageSent = false
        func forward(_ text: String) {
            if let language = parser.language, !languageSent {
                languageSent = true
                yield(.language(language))
            }
            if !text.isEmpty { yield(.delta(text)) }
        }

        let decoder = JSONDecoder()
        for try await line in bytes.lines {
            guard line.hasPrefix("data:") else { continue }
            let data = line.dropFirst("data:".count).trimmingCharacters(in: .whitespaces)
            if data == "[DONE]" {
                forward(parser.end())
                yield(.completed(translation: parser.translation, language: parser.language))
                return
            }
            guard let chunk = try? decoder.decode(ChatChunk.self, from: Data(data.utf8)) else { continue }
            // After the first chunk, the router reports failures in-band.
            if chunk.error != nil { throw ServiceError.server(status: 502) }
            if let usage = chunk.usage {
                yield(.usage(promptTokens: usage.promptTokens ?? 0, completionTokens: usage.completionTokens ?? 0, model: chunk.model))
            }
            forward(parser.push(chunk.choices?.first?.delta?.content ?? ""))
        }
        // A stream that stops without [DONE] is a failed request.
        throw ServiceError.invalidResponse
    }
}
