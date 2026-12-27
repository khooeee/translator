import Foundation
import TranslatorCore

/// How fast spoken translations are read.
@MainActor
struct SpeechSpeedPreference {
    let defaults: UserDefaults
    private static let key = "SpokenTranslationSpeed"

    var rate: Double {
        guard let stored = defaults.object(forKey: Self.key) as? NSNumber else {
            return InworldClient.Configuration.defaultSpeakingRate
        }
        return InworldClient.Configuration.clampedSpeakingRate(stored.doubleValue)
    }

    func select(_ rate: Double) {
        guard rate.isFinite else { return }
        defaults.set(InworldClient.Configuration.clampedSpeakingRate(rate), forKey: Self.key)
    }
}
