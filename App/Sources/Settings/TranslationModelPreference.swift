import Foundation
import TranslatorCore

/// The chat model translations are requested on. Nil keeps the client's
/// default model.
@MainActor
struct TranslationModelPreference {
    let defaults: UserDefaults
    private static let key = "TranslationModelID"
    private static let recommendedKey = "TranslationModelRecommendedOnly"

    var id: String? {
        defaults.string(forKey: Self.key).flatMap { $0.isEmpty ? nil : $0 }
    }

    func select(_ id: String) {
        defaults.set(id, forKey: Self.key)
    }

    /// Whether the Model picker shows only recommended models.
    var recommendedOnly: Bool {
        defaults.bool(forKey: Self.recommendedKey)
    }

    func setRecommendedOnly(_ on: Bool) {
        defaults.set(on, forKey: Self.recommendedKey)
    }
}
