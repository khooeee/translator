import UIKit

extension UIButton {
    /// Styles the button as a round switch: filled and tinted while on.
    func showOnOffPill(isOn: Bool, symbol: String) {
        var configuration = TranslationTheme.pill(
            fill: isOn ? TranslationTheme.original : TranslationTheme.translated,
            foreground: isOn ? TranslationTheme.accent : TranslationTheme.secondaryText
        )
        configuration.image = UIImage(systemName: symbol)
        self.configuration = configuration
        accessibilityValue = isOn ? String(localized: "On", bundle: .appLanguage) : String(localized: "Off", bundle: .appLanguage)
    }
}
