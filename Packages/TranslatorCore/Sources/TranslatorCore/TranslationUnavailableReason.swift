/// Why a finalized phrase has no translation.
public enum TranslationUnavailableReason: String, Codable, Sendable, Equatable {
    /// The request failed, or timed out, after any retry.
    case failed
    /// Dropped from the queue so translation could keep up with live speech.
    case skipped
    /// The session stopped before the translation finished.
    case cancelled
    /// Nothing translatable was recognized in the audio.
    case unintelligible
    /// No direction could be selected for a two-way translation.
    case outsideLanguagePair
    /// Inworld refused the request because a usage limit was reached.
    case limitReached
}
