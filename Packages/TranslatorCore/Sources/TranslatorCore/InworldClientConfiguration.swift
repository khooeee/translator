import Foundation

extension InworldClient {
    public struct Configuration: Sendable, Equatable {
        public static let defaultTTSVoice = "Ashley"
        public static let defaultTranslationModel = "google-ai-studio/gemini-3.5-flash-lite"
        /// Tried when the main model fails before answering.
        public static let fallbackTranslationModel = "anthropic/claude-haiku-5-5"
        /// Chat models recommended for live translation, as `provider/model`
        /// catalog ids: the default, its fallback, and a faster-quality option.
        public static let recommendedTranslationModels = [
            defaultTranslationModel,
            fallbackTranslationModel,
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
            translationFallbackModels: [String] = [Self.fallbackTranslationModel],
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

        /// Keeps a requested speed inside the range the service accepts.
        public static func clampedSpeakingRate(_ rate: Double) -> Double {
            guard rate.isFinite else { return defaultSpeakingRate }
            return min(max(rate, speakingRateRange.lowerBound), speakingRateRange.upperBound)
        }
    }
}
