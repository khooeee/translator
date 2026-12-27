import TranslatorCore

/// Always online; the harness does not simulate network changes.
struct AlwaysOnline: ConnectivityMonitoring {
    func updates() -> AsyncStream<Bool> {
        AsyncStream { continuation in
            continuation.yield(true)
        }
    }
}
