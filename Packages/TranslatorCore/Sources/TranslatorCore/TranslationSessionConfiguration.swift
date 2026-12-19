import Foundation

extension TranslationSession {
    public struct Configuration: Sendable {
        /// Back-and-forth replies. Each speaker's turn, however many
        /// sentences, goes to translation once they pause.
        public var conversation = TurnTaking(
            // Let short hesitations pass before committing a turn for translation.
            stt: STTConfiguration(
                endOfTurnConfidenceThreshold: 0.7,
                minEndOfTurnSilenceMilliseconds: 384,
                maxTurnSilenceMilliseconds: 1152
            ),
            maxTurnDuration: .seconds(15),
            // Recognition ends a turn after 0.4–1.2 s of silence; 1.2 s more
            // makes about 1.5 s of quiet before translating.
            sentences: SentenceGathering(maxPhraseDuration: .seconds(30), pause: .milliseconds(1200), waitsForPause: true)
        )
        /// One speaker at length: longer pauses are part of the talk, and
        /// translation waits for whole sentences.
        public var speech = TurnTaking(
            stt: STTConfiguration(
                endOfTurnConfidenceThreshold: 0.8,
                minEndOfTurnSilenceMilliseconds: 800,
                maxTurnSilenceMilliseconds: 2000
            ),
            maxTurnDuration: .seconds(20),
            sentences: SentenceGathering(maxPhraseDuration: .seconds(30), pause: .seconds(3))
        )
        /// Audio kept while disconnected, to send once reconnected. Older
        /// audio is dropped first. 256,000 bytes is 8 seconds.
        public var maxPendingAudioBytes = 256_000
        public var reconnectBaseDelay: Duration = .milliseconds(500)
        public var reconnectMaxDelay: Duration = .seconds(8)
        /// Consecutive failed attempts before the session gives up.
        public var maxReconnectAttempts = 6
        /// A connection that lasted this long resets the attempt count.
        public var stableConnectionInterval: Duration = .seconds(5)
        /// Stop a listening session after this long without recognized speech or playback.
        /// Inworld bills for all audio sent, including silence.
        public var idleTimeout: Duration? = .seconds(300)
        /// How long Stop waits for the service to finalize the last turn.
        public var finishTimeout: Duration = .seconds(2)
        /// How long Stop waits for translations already under way.
        public var translationDrainTimeout: Duration = .seconds(6)
        /// The longest rate-limit delay the session will wait out by itself.
        public var maxRateLimitWait: Duration = .seconds(15)
        /// How often timers and waits re-check their conditions.
        public var pollInterval: Duration = .milliseconds(100)

        public init() {}

        public func turnTaking(for mode: ListeningMode) -> TurnTaking {
            switch mode {
            case .conversation: conversation
            case .speech: speech
            }
        }
    }

    /// When a turn ends and goes to translation, for one listening mode.
    public struct TurnTaking: Sendable, Equatable {
        public var stt: STTConfiguration
        /// Ask the service to finalize a turn that has run this long, so
        /// someone speaking without pauses still gets translated.
        public var maxTurnDuration: Duration?
        /// Hold turns that end mid-sentence so the next words join them.
        /// Nil sends each turn to translation as soon as it ends.
        public var sentences: SentenceGathering?

        public init(stt: STTConfiguration, maxTurnDuration: Duration?, sentences: SentenceGathering? = nil) {
            self.stt = stt
            self.maxTurnDuration = maxTurnDuration
            self.sentences = sentences
        }
    }

    /// Gathers finished turns into whole sentences before translation.
    public struct SentenceGathering: Sendable, Equatable {
        /// A phrase open this long goes to translation at the end of its next
        /// turn, sentence or not.
        public var maxPhraseDuration: Duration
        /// Silence after a held turn that sends it to translation anyway.
        public var pause: Duration
        /// Hold complete sentences too, so everything said before the pause
        /// goes to translation together. False sends each complete sentence
        /// as soon as its turn ends.
        public var waitsForPause: Bool

        public init(maxPhraseDuration: Duration, pause: Duration, waitsForPause: Bool = false) {
            self.maxPhraseDuration = maxPhraseDuration
            self.pause = pause
            self.waitsForPause = waitsForPause
        }
    }
}
