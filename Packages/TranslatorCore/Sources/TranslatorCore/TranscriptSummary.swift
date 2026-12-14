/// The last completed summary and the settings that produced it.
public struct TranscriptSummary: Codable, Sendable {
    public enum Output: String, Codable, CaseIterable, Sendable {
        case short, detailed
    }

    public struct Options: Codable, Equatable, Sendable {
        public var output: Output
        public var language: TargetLanguage
        public var modelID: String
        public var effort: ReasoningEffort?

        public init(output: Output, language: TargetLanguage, modelID: String, effort: ReasoningEffort?) {
            self.output = output
            self.language = language
            self.modelID = modelID
            self.effort = effort
        }
    }

    public let options: Options
    public let text: String
}
