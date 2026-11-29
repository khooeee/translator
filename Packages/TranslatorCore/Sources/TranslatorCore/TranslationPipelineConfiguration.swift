import Foundation

extension TranslationPipeline {
    public struct Configuration: Sendable, Equatable {
        /// Requests in flight at once.
        public var maxConcurrent = 2
        /// Live captions: a current translation is worth more than a complete
        /// backlog.
        public var conversation = Pacing(maxWaiting: 6, requestTimeout: .seconds(12), contextSize: 3)
        /// A talk: every sentence matters, and earlier ones keep terms and
        /// names consistent.
        public var speech = Pacing(maxWaiting: nil, requestTimeout: .seconds(30), contextSize: 8)
        /// Total tries per phrase, for failures that might be momentary.
        public var maxAttempts = 2
        public var retryDelay: Duration = .milliseconds(300)

        public init() {}

        public func pacing(for mode: ListeningMode) -> Pacing {
            switch mode {
            case .conversation: conversation
            case .speech: speech
            }
        }
    }

    /// How phrases of one listening mode are queued and sent.
    public struct Pacing: Sendable, Equatable {
        /// Phrases allowed to wait behind those in flight; past that, the
        /// oldest is skipped. Nil never skips.
        public var maxWaiting: Int?
        public var requestTimeout: Duration
        /// Earlier phrases sent along for reference.
        public var contextSize: Int

        public init(maxWaiting: Int?, requestTimeout: Duration, contextSize: Int) {
            self.maxWaiting = maxWaiting
            self.requestTimeout = requestTimeout
            self.contextSize = contextSize
        }
    }
}
