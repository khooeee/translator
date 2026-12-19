import Foundation

extension Bundle {
    /// The interface translations selected in Settings. Pass to every `String(localized:)`.
    static var appLanguage: Bundle {
        AppLanguage.current.bundle
    }
}
