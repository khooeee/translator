import Foundation

public enum SessionEvent: Sendable, Equatable {
    case status(SessionStatus)
    /// A phrase was added or changed. Match on `phrase.id`.
    case phrase(Phrase)
    /// A provisional phrase turned out to contain no speech.
    case removed(PhraseID)
    /// Microphone level, 0 through 1.
    case level(Float)
    case notice(SessionNotice)
    /// This phrase's translation is being spoken aloud; nil once nothing is.
    case speaking(PhraseID?)
    /// The word currently audible within a translation, or nil during a pause.
    case spokenWord(PhraseID, NSRange?)
    /// The number of finished translations waiting to be spoken.
    case speechQueueDepth(Int)
}
