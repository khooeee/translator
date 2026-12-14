import Foundation
import TranslatorCore

/// The choices on the Summarize screen. Only Go commits a model and effort.
@MainActor
struct SummarySettings {
    let preference: ModelPreference
    var options: TranscriptSummary.Options
    private(set) var model: InworldClient.Model?

    init(defaults: UserDefaults, language: TargetLanguage) {
        preference = ModelPreference(defaults: defaults, usage: .summary)
        options = .init(output: .short, language: language, modelID: preference.id, effort: nil)
    }

    private var effortKey: String { "SummaryEffort." + options.modelID }

    mutating func select(_ model: InworldClient.Model) {
        guard self.model?.id != model.id else { return }
        self.model = model
        options.modelID = model.id
        let available = model.reasoningEfforts
        let saved = preference.defaults.string(forKey: effortKey).flatMap(ReasoningEffort.init(rawValue:))
        // Prefer Extra High, or the strongest supported level below it.
        options.effort = available.first { $0 == saved } ?? available.last { $0 != .max } ?? available.first
    }

    func remember() {
        preference.select(options.modelID)
        if let effort = options.effort {
            preference.defaults.set(effort.rawValue, forKey: effortKey)
        }
    }
}

extension ReasoningEffort {
    var title: String {
        switch self {
        case .none: String(localized: "None")
        case .minimal: String(localized: "Minimal")
        case .low: String(localized: "Low")
        case .medium: String(localized: "Medium")
        case .high: String(localized: "High")
        case .xhigh: String(localized: "Extra High")
        case .max: String(localized: "Max")
        }
    }
}

extension TranscriptSummary.Output {
    var title: String {
        switch self {
        case .short: String(localized: "Short Summary")
        case .detailed: String(localized: "Detailed Summary")
        }
    }

    var subtitle: String {
        switch self {
        case .short: String(localized: "The main point and outcome in up to three sentences.")
        case .detailed: String(localized: "Key details grouped by topic, plus any decisions and next steps.")
        }
    }
}
