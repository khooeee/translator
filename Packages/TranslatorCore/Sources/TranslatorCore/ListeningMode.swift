import Foundation

/// How a session listens and translates.
public enum ListeningMode: String, Sendable, Equatable, CaseIterable {
    /// People taking turns. Each short turn is translated quickly, both ways
    /// when two languages are chosen.
    case conversation
    /// One person talking at length. Turns run longer and are gathered into
    /// whole sentences, so each translation has more to work with.
    case speech
}
