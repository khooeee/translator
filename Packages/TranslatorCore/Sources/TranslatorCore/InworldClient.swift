import Foundation

/// Talks to the Inworld API directly with the user's API key: credentials for
/// the STT socket, translations through chat completions, and speech through
/// streaming TTS.
///
/// The key is read through `apiKey` on every use, so a key saved or changed
/// in Settings takes effect on the next connection or request.
public struct InworldClient: CredentialProviding, Translating, SpeechSynthesizing {
    public struct Configuration: Sendable, Equatable {
        public static let defaultTTSVoice = "Ashley"
        public static let defaultTranslationModel = "google-ai-studio/gemini-3.5-flash-lite"
        /// Chat models recommended for live translation, as `provider/model`
        /// catalog ids: the default, its fallback, and a faster-quality option.
        public static let recommendedTranslationModels = [
            defaultTranslationModel,
            "anthropic/claude-haiku-5-5",
            "google-ai-studio/gemini-3.8-flash",
        ]
        public static let defaultSpeakingRate = 1.25
        /// The speeds the service accepts, from slowest to fastest.
        public static let speakingRateRange: ClosedRange<Double> = 0.5...1.5

        public var baseURL: URL
        public var sttModel: String
        public var translationModel: String
        /// Tried in order if the main model fails before answering.
        public var translationFallbackModels: [String]
        /// Sent as `reasoning_effort`. "none" turns thinking off where the
        /// model allows it; models that always think use their lowest level.
        public var translationReasoningEffort: String?
        public var ttsModel: String
        public var ttsVoice: String

        public init(
            baseURL: URL = URL(string: "https://api.inworld.ai")!,
            sttModel: String = "inworld/inworld-stt-1",
            translationModel: String = Self.defaultTranslationModel,
            translationFallbackModels: [String] = ["anthropic/claude-haiku-5-5"],
            translationReasoningEffort: String? = "none",
            ttsModel: String = "inworld-tts-2-flash",
            ttsVoice: String = Self.defaultTTSVoice
        ) {
            self.baseURL = baseURL
            self.sttModel = sttModel
            self.translationModel = translationModel
            self.translationFallbackModels = translationFallbackModels
            self.translationReasoningEffort = translationReasoningEffort
            self.ttsModel = ttsModel
            self.ttsVoice = ttsVoice
        }

        var sttWebSocketURL: URL { url(path: "/stt/v1/transcribe:streamBidirectional", webSocket: true)! }
        var chatCompletionsURL: URL { url(path: "/v1/chat/completions")! }
        var ttsStreamURL: URL { url(path: "/tts/v1/voice:stream")! }

        /// `path` under the base URL, after any path the base URL already has.
        func url(path: String, query: [URLQueryItem]? = nil, webSocket: Bool = false) -> URL? {
            guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else { return nil }
            if webSocket { components.scheme = components.scheme == "http" ? "ws" : "wss" }
            components.path = components.path.trimmingSuffix("/") + path
            if let query {
                components.queryItems = query
                // Preserve plus signs in opaque page tokens for form-style query decoders.
                components.percentEncodedQuery = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
            }
            return components.url
        }
    }

    public struct Voice: Decodable, Identifiable, Sendable {
        private let voiceId: String
        private let displayName: String?
        public let languageCode: String?
        public let gender: String?
        public let ageGroup: String?
        public let tags: [String]?
        public let categories: [String]?
        public let source: String?
        public let description: String?
        public let promptLanguages: [String]?

        public var id: String { voiceId }
        public var name: String { displayName.flatMap { $0.isEmpty ? nil : $0 } ?? voiceId }
    }

    /// The longest text one streaming TTS request accepts, in UTF-16 units.
    static let maxSpeechLength = 4000

    let configuration: Configuration
    let selectedVoiceID: @Sendable (TargetLanguage) async -> String?
    let selectedSpeakingRate: @Sendable () async -> Double
    /// Nil keeps `configuration.translationModel`.
    let selectedTranslationModel: @Sendable () async -> String?
    let apiKey: @Sendable () async -> String?
    let session: URLSession

    public init(
        configuration: Configuration = Configuration(),
        session: URLSession? = nil,
        selectedVoiceID: @escaping @Sendable (TargetLanguage) async -> String? = { _ in nil },
        selectedSpeakingRate: @escaping @Sendable () async -> Double = { InworldClient.Configuration.defaultSpeakingRate },
        selectedTranslationModel: @escaping @Sendable () async -> String? = { nil },
        apiKey: @escaping @Sendable () async -> String?
    ) {
        self.configuration = configuration
        self.selectedVoiceID = selectedVoiceID
        self.selectedSpeakingRate = selectedSpeakingRate
        self.selectedTranslationModel = selectedTranslationModel
        self.apiKey = apiKey
        if let session {
            self.session = session
        } else {
            let sessionConfiguration = URLSessionConfiguration.ephemeral
            sessionConfiguration.timeoutIntervalForRequest = 15
            sessionConfiguration.waitsForConnectivity = false
            self.session = URLSession(configuration: sessionConfiguration)
        }
    }

    /// The Portal's Base64 credential, used as-is: it is already encoded.
    func authorization() async throws -> String {
        guard let key = await apiKey()?.trimmingCharacters(in: .whitespacesAndNewlines), !key.isEmpty else {
            throw ServiceError.notConfigured
        }
        return "Basic \(key)"
    }

    // MARK: CredentialProviding

    public func sttCredential() async throws -> STTCredential {
        STTCredential(
            authorization: try await authorization(),
            websocketURL: configuration.sttWebSocketURL,
            modelID: configuration.sttModel
        )
    }

    // MARK: Translating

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
