import UIKit

extension UITableViewCell {
    /// Marks the row as the current choice for VoiceOver, with a checkmark
    /// unless the row shows its own accessory.
    func showsSelection(_ selected: Bool, checkmark: Bool = true) {
        if checkmark { accessoryType = selected ? .checkmark : .none }
        if selected {
            accessibilityTraits.insert(.selected)
        } else {
            accessibilityTraits.remove(.selected)
        }
    }
}
