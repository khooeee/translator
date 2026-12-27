import Foundation

/// Talks to the Inworld API directly with the user's API key: credentials for
/// the STT socket, translations through chat completions, and speech through
/// streaming TTS.
///
/// The key is read through `apiKey` on every use, so a key saved or changed
/// in Settings takes effect on the next connection or request.
public struct InworldClient: CredentialProviding, Translating, SpeechSynthesizing {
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
}
