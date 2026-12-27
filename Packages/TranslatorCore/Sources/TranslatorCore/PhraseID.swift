/// Identifies one phrase for the lifetime of the app. IDs increase in the
/// order phrases were first heard, so sorting by ID is sorting by time.
public struct PhraseID: Hashable, Comparable, Sendable, CustomStringConvertible {
    public let rawValue: Int

    public init(_ rawValue: Int) {
        self.rawValue = rawValue
    }

    public static func < (lhs: PhraseID, rhs: PhraseID) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public var description: String { "#\(rawValue)" }
}
