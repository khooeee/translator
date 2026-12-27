import Foundation

/// The screens under ⋯ → Settings, in menu order.
enum SettingsScreen: CaseIterable {
    case apiKey
    case model
    case speed
    case theme
    case voice

    var title: String {
        switch self {
        case .apiKey: String(localized: "Inworld API Key", bundle: .appLanguage)
        case .model: String(localized: "Model", bundle: .appLanguage)
        case .speed: String(localized: "Speed", bundle: .appLanguage)
        case .theme: String(localized: "Theme", bundle: .appLanguage)
        case .voice: String(localized: "Voice", bundle: .appLanguage)
        }
    }

    var icon: String {
        switch self {
        case .apiKey: "key"
        case .model: "cpu"
        case .speed: "speedometer"
        case .theme: "paintpalette"
        case .voice: "waveform"
        }
    }
}
