import Foundation
import TranslatorCore

extension InworldClient.Model {
    /// "$0.30 input · $2.50 output per 1M tokens", omitting an unpriced side.
    var priceSummary: String? {
        var parts: [String] = []
        if let inputPricePerMillion {
            parts.append(String(localized: "\(Self.format(inputPricePerMillion)) input", bundle: .appLanguage))
        }
        if let outputPricePerMillion {
            parts.append(String(localized: "\(Self.format(outputPricePerMillion)) output", bundle: .appLanguage))
        }
        guard !parts.isEmpty else { return nil }
        let prices = parts.joined(separator: " · ")
        return String(localized: "\(prices) per 1M tokens", bundle: .appLanguage)
    }

    private static func format(_ usd: Double) -> String {
        usd.formatted(.currency(code: "USD").locale(AppLanguage.current.locale).precision(.fractionLength(2...4)))
    }
}
