import TranslatorCore
import UIKit

extension SessionStatus {
    var displayName: String {
        switch self {
        case .idle: String(localized: "Ready", bundle: .appLanguage)
        case .starting: String(localized: "Connecting…", bundle: .appLanguage)
        case .listening: String(localized: "Listening", bundle: .appLanguage)
        case .reconnecting: String(localized: "Reconnecting…", bundle: .appLanguage)
        case .waitingForNetwork: String(localized: "Waiting for network…", bundle: .appLanguage)
        case .interrupted: String(localized: "Paused while another app uses the microphone", bundle: .appLanguage)
        case .finishing: String(localized: "Finishing…", bundle: .appLanguage)
        }
    }

    /// For places with room for only a few words.
    var shortDisplayName: String {
        self == .interrupted ? String(localized: "Mic paused", bundle: .appLanguage) : displayName
    }

    var color: UIColor {
        switch self {
        case .idle, .finishing: .systemGray
        case .starting, .reconnecting, .interrupted: .systemOrange
        case .listening: .systemGreen
        case .waitingForNetwork: .systemRed
        }
    }
}
