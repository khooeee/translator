import TranslatorCore
import UIKit

@MainActor
extension UIContentUnavailableConfiguration {
    static func loading(_ text: String) -> Self {
        var configuration = loading()
        configuration.text = text
        return configuration
    }

    static func message(_ title: String, detail: String) -> Self {
        var configuration = empty()
        configuration.text = title
        configuration.secondaryText = detail
        return configuration
    }

    /// Why a list from Inworld couldn't load, with a button to try again.
    static func loadFailure(_ title: String, error: any Error, retry: @escaping () -> Void) -> Self {
        let detail = switch error as? ServiceError {
        case .notConfigured: String(localized: "Add your Inworld API key from the Translator menu.", bundle: .appLanguage)
        case .unauthorized: String(localized: "Check your Inworld API key and its read permissions.", bundle: .appLanguage)
        default: String(localized: "Check your connection and try again.", bundle: .appLanguage)
        }
        return message(title, detail: detail)
            .button(String(localized: "Try Again", bundle: .appLanguage), action: retry)
    }

    func button(_ title: String, action: @escaping () -> Void) -> Self {
        var configuration = self
        configuration.button = .bordered()
        configuration.button.title = title
        configuration.buttonProperties.primaryAction = UIAction { _ in action() }
        return configuration
    }
}
