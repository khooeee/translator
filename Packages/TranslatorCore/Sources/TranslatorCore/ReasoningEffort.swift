/// Inworld's reasoning_effort values, from least to most computation.
public enum ReasoningEffort: String, CaseIterable, Codable, Sendable {
    case none, minimal, low, medium, high, xhigh, max
}
