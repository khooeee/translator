import Foundation
import TranslatorCore

/// The model and effort are saved when the user taps Summarize.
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
        case .none: String(localized: "None", bundle: .appLanguage)
        case .minimal: String(localized: "Minimal", bundle: .appLanguage)
        case .low: String(localized: "Low", bundle: .appLanguage)
        case .medium: String(localized: "Medium", bundle: .appLanguage)
        case .high: String(localized: "High", bundle: .appLanguage)
        case .xhigh: String(localized: "Extra High", bundle: .appLanguage)
        case .max: String(localized: "Max", bundle: .appLanguage)
        }
    }
}

extension TranscriptSummary.Output {
    var title: String {
        switch self {
        case .short: String(localized: "Short Summary", bundle: .appLanguage)
        case .detailed: String(localized: "Detailed Summary", bundle: .appLanguage)
        }
    }

    var subtitle: String {
        switch self {
        case .short: String(localized: "The main point and outcome in up to three sentences.", bundle: .appLanguage)
        case .detailed: String(localized: "Key details grouped by topic, plus any decisions and next steps.", bundle: .appLanguage)
        }
    }
}
