/// Spoken translations: 24 kHz mono signed 16-bit little-endian PCM.
public enum SpeechAudio {
    public static let sampleRate = 24_000
}

public protocol SpeechSynthesizing: Sendable {
    /// Streams `text` as `SpeechAudio` with optional word timing as it is generated.
    /// Cancelling the consumer cancels the request.
    func synthesize(_ text: String, language: TargetLanguage) -> AsyncThrowingStream<SpeechChunk, Error>
}
