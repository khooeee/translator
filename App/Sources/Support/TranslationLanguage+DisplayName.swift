import Foundation
import TranslatorCore

extension TranslationLanguage {
    var displayName: String {
        name(in: AppLanguage.current.locale)
    }

    /// Chinese is written in Simplified Chinese, Cantonese in Hong Kong Traditional Chinese.
    var localizationIdentifier: String {
        switch self {
        case .chinese: "zh-Hans"
        case .cantonese: "zh-HK"
        default: rawValue
        }
    }
}
