import Foundation

/// When each stage of a phrase happened, for latency measurement.
public struct PhraseTiming: Codable, Sendable, Equatable {
    public var startedAt: Date
    public var finalizedAt: Date?
    public var translationStartedAt: Date?
    public var translationCompletedAt: Date?

    public init(startedAt: Date) {
        self.startedAt = startedAt
    }

    /// Time from the final transcript to the first translated text.
    public var firstTextLatency: TimeInterval? {
        guard let finalizedAt, let translationStartedAt else { return nil }
        return translationStartedAt.timeIntervalSince(finalizedAt)
    }

    /// Time from the final transcript to the complete translation.
    public var translationLatency: TimeInterval? {
        guard let finalizedAt, let translationCompletedAt else { return nil }
        return translationCompletedAt.timeIntervalSince(finalizedAt)
    }
}
