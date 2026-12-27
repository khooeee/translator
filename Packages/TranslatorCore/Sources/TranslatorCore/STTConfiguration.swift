public struct STTConfiguration: Sendable, Equatable {
    public var sampleRate: Int
    /// Preferred spoken language. Nil uses automatic detection.
    public var languageHint: TranslationLanguage?
    /// Turn-detection tuning. Nil leaves the server default in place.
    public var endOfTurnConfidenceThreshold: Double?
    public var minEndOfTurnSilenceMilliseconds: Int?
    public var maxTurnSilenceMilliseconds: Int?

    public init(
        sampleRate: Int = AudioChunk.sampleRate,
        endOfTurnConfidenceThreshold: Double? = nil,
        minEndOfTurnSilenceMilliseconds: Int? = nil,
        maxTurnSilenceMilliseconds: Int? = nil,
        languageHint: TranslationLanguage? = nil
    ) {
        self.sampleRate = sampleRate
        self.endOfTurnConfidenceThreshold = endOfTurnConfidenceThreshold
        self.minEndOfTurnSilenceMilliseconds = minEndOfTurnSilenceMilliseconds
        self.maxTurnSilenceMilliseconds = maxTurnSilenceMilliseconds
        self.languageHint = languageHint
    }
}
