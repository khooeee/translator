import Foundation

extension InworldClient {
    // MARK: SpeechSynthesizing

    public func synthesize(_ text: String, language: TargetLanguage) -> AsyncThrowingStream<SpeechChunk, Error> {
        .producing(mapError: Self.normalize) { yield in
            try await self.runSynthesis(text, language: language, yield: yield)
        }
    }

    func runSynthesis(_ text: String, language: TargetLanguage, yield: @Sendable (SpeechChunk) -> Void) async throws {
        let original = text
        var text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        while text.utf16.count > Self.maxSpeechLength {
            text.removeLast()
        }
        guard !text.isEmpty else { return }

        let voiceID = await selectedVoiceID(language) ?? configuration.ttsVoice
        let speakingRate = Self.clampedSpeakingRate(await selectedSpeakingRate())
        let body = SpeechRequest(
            text: text,
            voiceId: voiceID,
            modelId: configuration.ttsModel,
            language: language.rawValue,
            timestampType: "WORD",
            timestampTransportStrategy: "SYNC",
            // PCM is headerless; LINEAR16 would put a WAV header on every chunk.
            audioConfig: .init(
                audioEncoding: "PCM",
                sampleRateHertz: SpeechAudio.sampleRate,
                // The service takes the speed inside audioConfig, not on the request.
                speakingRate: speakingRate
            )
        )
        let bytes = try await post(body, to: configuration.ttsStreamURL)

        // Alignment is relative to the trimmed text sent to Inworld.
        var alignment = InworldSpeechAlignment(text: text, original: original)
        let decoder = JSONDecoder()
        for try await line in bytes.lines {
            guard let chunk = try? decoder.decode(SpeechResponse.self, from: Data(line.utf8)) else { continue }
            // Failures after the response has started arrive in-band.
            if let error = chunk.error { throw Self.error(forStatusCode: error.code) }
            guard let result = chunk.result else { continue }
            let pcm = result.audioContent.flatMap { Data(base64Encoded: $0) } ?? Data()
            let words = result.alignment.map { alignment.consume($0) } ?? []
            if !pcm.isEmpty || !words.isEmpty {
                yield(SpeechChunk(pcm: pcm, words: words))
            }
        }
    }

    /// Keeps a requested speed inside the range the service accepts.
    static func clampedSpeakingRate(_ rate: Double) -> Double {
        guard rate.isFinite else { return Configuration.defaultSpeakingRate }
        return min(max(rate, Configuration.speakingRateRange.lowerBound), Configuration.speakingRateRange.upperBound)
    }
}
