import Foundation

extension UserDefaults {
    /// The choice saved under `key`, or nil when nothing valid is saved.
    func choice<Choice: RawRepresentable<String>>(forKey key: String) -> Choice? {
        string(forKey: key).flatMap(Choice.init(rawValue:))
    }
}
