public enum AudioCaptureEvent: Sendable, Equatable {
    /// The system took the microphone away, for example for a phone call.
    case interruptionBegan
    /// The interruption is over. `resumed` is false when capture could not or
    /// should not restart on its own.
    case interruptionEnded(resumed: Bool)
    /// Capture stopped and cannot recover.
    case failed
}

public struct AudioCaptureStream: Sendable {
    /// Ends when capture stops. Buffering is bounded by the producer.
    public let chunks: AsyncStream<AudioChunk>
    public let events: AsyncStream<AudioCaptureEvent>

    public init(chunks: AsyncStream<AudioChunk>, events: AsyncStream<AudioCaptureEvent>) {
        self.chunks = chunks
        self.events = events
    }
}

public enum AudioCaptureError: Error, Sendable, Equatable {
    case permissionDenied
    case unavailable
}

public protocol AudioCapturing: Sendable {
    /// Asks for microphone permission if needed and starts capturing.
    /// Route and configuration changes are handled inside the implementation;
    /// the returned stream keeps delivering across them.
    func start() async throws -> AudioCaptureStream
    /// Stops capturing and releases the microphone. Safe to call when stopped.
    func stop() async
}
