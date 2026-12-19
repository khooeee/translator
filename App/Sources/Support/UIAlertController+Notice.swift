import UIKit

extension UIAlertController {
    /// An alert that only needs acknowledging.
    static func notice(_ title: String, message: String) -> UIAlertController {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: String(localized: "OK", bundle: .appLanguage), style: .default))
        return alert
    }
}
