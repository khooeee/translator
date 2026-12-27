import Foundation

public enum ServiceError: Error, Sendable, Equatable {
    /// No API key has been saved yet.
    case notConfigured
    /// Inworld rejected the API key.
    case unauthorized
    /// A short-term rate limit; retry after the given delay.
    case rateLimited(retryAfter: TimeInterval?)
    /// The account is out of credits; retrying soon will not help.
    case quotaExceeded
    case server(status: Int)
    /// The request never completed: no network, timeout, connection lost.
    case transport
    case invalidResponse

    /// Whether repeating the same request might succeed.
    public var isTransient: Bool {
        switch self {
        case .server, .transport, .invalidResponse: return true
        case .notConfigured, .unauthorized, .rateLimited, .quotaExceeded: return false
        }
    }
}
