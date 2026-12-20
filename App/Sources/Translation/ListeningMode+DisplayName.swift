import Foundation
import TranslatorCore

extension ListeningMode {
    var displayName: String {
        switch self {
        case .conversation: String(localized: "Conversation", bundle: .appLanguage)
        case .speech: String(localized: "Speech", bundle: .appLanguage)
        }
    }
}
