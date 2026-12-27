import Foundation

@MainActor
struct ThemePreference {
    let defaults: UserDefaults
    private static let key = "TranslationTheme"

    var selected: ThemePreset {
        defaults.choice(forKey: Self.key) ?? .defaultValue
    }

    func select(_ preset: ThemePreset) {
        defaults.set(preset.rawValue, forKey: Self.key)
    }
}
