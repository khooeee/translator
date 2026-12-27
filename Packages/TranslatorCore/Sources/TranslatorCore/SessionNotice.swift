import Foundation

/// Something the user should be told about why the session ended or degraded.
public enum SessionNotice: Sendable, Equatable {
    case microphoneDenied
    case microphoneUnavailable
    /// No API key has been saved.
    case notConfigured
    /// Inworld rejected the API key.
    case unauthorized
    case usageLimitReached(retryAfter: TimeInterval?)
    case connectionFailed
    case serviceRejectedRequest
    case stoppedAfterSilence
    case stoppedInBackground
    case stoppedByInterruption
    /// Translations are being refused by a usage limit; listening continues.
    case translationLimited
    /// The translation could not be spoken aloud; captions continue.
    case speechUnavailable
}
