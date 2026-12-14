import Foundation
import TranslatorCore

/// The two pickers share a catalog but have independent choices and filters.
@MainActor
struct ModelPreference {
    enum Usage: String {
        case translation = "Translation"
        case summary = "Summary"
    }

    let defaults: UserDefaults
    let usage: Usage
    private var key: String { usage.rawValue + "ModelID" }
    private var recommendedKey: String { usage.rawValue + "ModelRecommendedOnly" }

    private static let neon = "google-ai-studio/gemini-4-neon"
    private static let summaryModels = [
        neon: "Gemini 4 Neon",
        "anthropic/claude-opus-5-5": "Claude Opus 5.5",
        "openai/gpt-6.3-astra": "GPT-6.3 Astra",
    ]

    var id: String {
        if let stored = defaults.string(forKey: key), !stored.isEmpty { return stored }
        return usage == .summary ? Self.neon : InworldClient.Configuration.defaultTranslationModel
    }

    func select(_ id: String) {
        defaults.set(id, forKey: key)
    }

    func isRecommended(_ model: InworldClient.Model) -> Bool {
        usage == .summary ? Self.summaryModels[model.id] != nil : model.isRecommended
    }

    func name(for model: InworldClient.Model) -> String {
        usage == .summary ? Self.summaryModels[model.id] ?? model.name : model.name
    }

    var recommendedOnly: Bool {
        defaults.object(forKey: recommendedKey) as? Bool ?? (usage == .summary)
    }

    func setRecommendedOnly(_ on: Bool) {
        defaults.set(on, forKey: recommendedKey)
    }
}
