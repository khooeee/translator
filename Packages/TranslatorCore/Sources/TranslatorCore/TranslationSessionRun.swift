import Foundation

extension TranslationSession {
    /// The languages and mode of one run.
    struct Languages {
        let source: TranslationLanguage?
        let target: TargetLanguage
        let mode: ListeningMode

        var bidirectional: Bool { mode == .conversation && source != nil && source != target }

        var fixedSourceCode: String? { bidirectional ? nil : source?.rawValue }
    }

    struct Run {
        let id: Int
        let languages: Languages
        var startup: Task<Void, Never>
        var pump: Task<Void, Never>?
        var supervisor: Task<Void, Never>?
        var auxiliary: [Task<Void, Never>] = []
    }
}
