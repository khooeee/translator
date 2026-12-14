import Foundation
import TranslatorCore

extension ListeningMode {
    var displayName: String {
        switch self {
        case .conversation: String(localized: "Conversation")
        case .speech: String(localized: "Speech")
        }
    }
}
