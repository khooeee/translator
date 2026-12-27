import Foundation

/// Opens Inworld STT connections with `URLSessionWebSocketTask`.
public struct WebSocketSTTConnector: STTConnecting {
    private let session: URLSession
    private let openTimeout: Duration

    public init(session: URLSession = URLSession(configuration: .ephemeral), openTimeout: Duration = .seconds(10)) {
        self.session = session
        self.openTimeout = openTimeout
    }

    public func connect(
        credential: STTCredential,
        configuration: STTConfiguration
    ) async throws -> any STTConnection {
        let config = try STTWire.configMessage(modelID: credential.modelID, configuration: configuration)

        // The key goes in a header, never in the URL, where it would be logged.
        var request = URLRequest(url: credential.websocketURL)
        request.setValue(credential.authorization, forHTTPHeaderField: "Authorization")
        let task = session.webSocketTask(with: request)
        task.resume()

        // The send completes once the socket is open and the config is
        // written, so it doubles as the signal that the handshake succeeded.
        // A stuck handshake is cut by the watchdog; cancelling the caller
        // cuts it too.
        let watchdog = Task { [openTimeout] in
            try await Task.sleep(for: openTimeout)
            task.cancel()
        }
        defer { watchdog.cancel() }
        do {
            try await withTaskCancellationHandler {
                try await task.send(.string(config))
            } onCancel: {
                task.cancel()
            }
        } catch {
            task.cancel()
            if Task.isCancelled { throw CancellationError() }
            throw STTConnectionError.connectFailed
        }
        return WebSocketSTTConnection(task: task)
    }
}
