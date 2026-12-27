import Foundation

public enum STTEvent: Sendable, Equatable {
    /// The whole text of the current turn so far. Replaces the previous interim.
    case interim(String)
    /// The committed text of the turn. Later audio starts a new turn.
    case final(String)
    case speechStarted
    case speechStopped
    case usage(audioMilliseconds: Int)
}

public protocol STTConnection: Sendable {
    /// Results from the service, for a single consumer. Ends when the
    /// connection closes; throws if it closed abnormally.
    var events: AsyncThrowingStream<STTEvent, Error> { get }
    func send(audio: Data) async throws
    /// Asks the service to finalize the current turn and keep listening.
    func endTurn() async throws
    /// Signals the end of audio and waits, up to `timeout`, for the service to
    /// deliver its last results and close.
    func finish(timeout: Duration) async
    /// Closes immediately, discarding anything pending.
    func cancel()
}

public protocol STTConnecting: Sendable {
    func connect(credential: STTCredential, configuration: STTConfiguration) async throws -> any STTConnection
}
