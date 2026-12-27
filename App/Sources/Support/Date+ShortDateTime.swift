import Foundation

extension Date {
    /// A short date and time in the app's language.
    var shortDateTime: String {
        formatted(Date.FormatStyle(date: .abbreviated, time: .shortened, locale: AppLanguage.current.locale))
    }
}
