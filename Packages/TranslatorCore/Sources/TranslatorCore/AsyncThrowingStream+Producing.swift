extension AsyncThrowingStream where Element: Sendable, Failure == Error {
    /// A stream fed by `produce` on its own task. The stream finishes when
    /// `produce` returns, or throws its error passed through `mapError`.
    /// Cancelling the consumer cancels the task.
    public static func producing(
        mapError: @escaping @Sendable (Error) -> Error = { $0 },
        _ produce: @escaping @Sendable (_ yield: @Sendable (Element) -> Void) async throws -> Void
    ) -> AsyncThrowingStream<Element, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await produce { continuation.yield($0) }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: mapError(error))
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
