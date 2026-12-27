import Foundation

final class WebSocketSTTConnection: STTConnection {
    let events: AsyncThrowingStream<STTEvent, Error>
    private let task: URLSessionWebSocketTask
    private let receiver: Task<Void, Never>

    init(task: URLSessionWebSocketTask) {
        self.task = task
        let (events, continuation) = AsyncThrowingStream<STTEvent, Error>.makeStream()
        self.events = events
        self.receiver = Task {
            do {
                while true {
                    let text: String
                    switch try await task.receive() {
                    case .string(let string): text = string
                    case .data(let data): text = String(decoding: data, as: UTF8.self)
                    @unknown default: continue
                    }
                    switch STTWire.decode(text) {
                    case .event(let event):
                        continuation.yield(event)
                    case .error(let error):
                        // The service closes after an error frame; do not wait for it.
                        continuation.finish(throwing: error)
                        task.cancel(with: .normalClosure, reason: nil)
                        return
                    case .ignored:
                        break
                    }
                }
            } catch {
                if task.closeCode == .normalClosure {
                    continuation.finish()
                } else {
                    continuation.finish(throwing: STTConnectionError.disconnected)
                }
            }
        }
        // If the consumer goes away, stop the socket.
        continuation.onTermination = { termination in
            if case .cancelled = termination { task.cancel(with: .goingAway, reason: nil) }
        }
    }

    func send(audio: Data) async throws {
        try await task.send(.data(audio))
    }

    func endTurn() async throws {
        try await task.send(.string(STTWire.endTurn))
    }

    func finish(timeout: Duration) async {
        // After closeStream the service finalizes pending audio, reports
        // usage, and closes. Results keep flowing through `events` meanwhile.
        try? await task.send(.string(STTWire.closeStream))
        _ = await receiver.value(within: timeout)
        task.cancel(with: .normalClosure, reason: nil)
    }

    func cancel() {
        task.cancel(with: .goingAway, reason: nil)
    }
}
