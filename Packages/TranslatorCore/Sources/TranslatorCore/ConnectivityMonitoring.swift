public protocol ConnectivityMonitoring: Sendable {
    /// Emits whether the network is usable, starting with the current state.
    func updates() -> AsyncStream<Bool>
}
