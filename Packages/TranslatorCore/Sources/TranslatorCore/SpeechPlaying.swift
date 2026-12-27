import Foundation

public protocol SpeechPlaying: Sendable {
    /// Plays `SpeechAudio` as it arrives and returns once all of it has been
    /// heard. Throws `CancellationError` if the calling task is cancelled,
    /// after stopping the sound. One call at a time.
    /// Calls `onWord` with the audible word's text range, or nil during a pause.
    func play(
        _ audio: AsyncThrowingStream<SpeechChunk, Error>,
        onWord: @escaping @Sendable (NSRange?) -> Void
    ) async throws
}
