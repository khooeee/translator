import UIKit

extension UIConfigurationTextAttributesTransformer {
    /// Sets the font, looked up each time so it follows the text size, and optionally the color.
    static func font(_ font: @autoclosure @escaping @Sendable () -> UIFont, color: UIColor? = nil) -> Self {
        Self { attributes in
            var attributes = attributes
            attributes.font = font()
            if let color { attributes.foregroundColor = color }
            return attributes
        }
    }
}
