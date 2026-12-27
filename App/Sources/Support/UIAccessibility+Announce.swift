import UIKit

extension UIAccessibility {
    /// Has VoiceOver say `text` now.
    @MainActor
    static func announce(_ text: String) {
        post(notification: .announcement, argument: text)
    }
}
