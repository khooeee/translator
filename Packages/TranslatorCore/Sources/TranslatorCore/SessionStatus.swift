public enum SessionStatus: Sendable, Equatable {
    case idle
    /// Getting microphone access and opening the first connection.
    case starting
    case listening
    /// The connection dropped; a new one is being opened.
    case reconnecting
    case waitingForNetwork
    /// Another app, such as a phone call, has taken the microphone.
    case interrupted
    /// Stop was requested; the microphone is off and the last results are
    /// being collected.
    case finishing

    /// True while the session holds, or is about to hold, the microphone.
    public var isRunning: Bool {
        switch self {
        case .idle, .finishing: return false
        case .starting, .listening, .reconnecting, .waitingForNetwork, .interrupted: return true
        }
    }
}
