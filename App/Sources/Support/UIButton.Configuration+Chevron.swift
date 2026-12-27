import UIKit

extension UIButton.Configuration {
    /// A trailing chevron for titles that reveal more information.
    mutating func addChevron() {
        image = UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold))
        imagePlacement = .trailing
        imagePadding = 6
    }
}
