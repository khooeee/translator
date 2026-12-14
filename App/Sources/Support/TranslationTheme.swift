import UIKit

enum TranslationTheme {
    static let accent = adaptive { $0.accent }
    static let canvas = adaptive { $0.canvas }
    static let original = adaptive { $0.original }
    static let translated = adaptive { $0.translated }
    static let outline = adaptive { $0.outline }
    static let secondaryText = adaptive { $0.secondaryText }
    static let primary = UIColor { color($0[ThemePreset.self].palette.primary) }
    static let stop = color(0xB82C29)

    @MainActor private static var buttonBackgrounds: [ThemePreset: UIImage] = [:]

    @MainActor
    private static func buttonBackground(for preset: ThemePreset) -> UIImage {
        if let image = buttonBackgrounds[preset] { return image }
        let palette = preset.palette
        let size = CGSize(width: 256, height: 48)
        let colors = [palette.button.start, palette.button.middle, palette.primary].map { color($0).cgColor }
        let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors as CFArray, locations: nil)
        let image = UIGraphicsImageRenderer(size: size).image { context in
            guard let gradient else { return }
            context.cgContext.drawLinearGradient(
                gradient, start: CGPoint(x: 0, y: size.height), end: CGPoint(x: size.width, y: 0), options: []
            )
        }
        buttonBackgrounds[preset] = image
        return image
    }

    @MainActor
    static func configurePrimaryButton(_ button: UIButton, customize: (inout UIButton.Configuration) -> Void) {
        var configuration = UIButton.Configuration.filled()
        configuration.cornerStyle = .capsule
        configuration.buttonSize = .large
        configuration.baseBackgroundColor = primary
        configuration.baseForegroundColor = .white
        customize(&configuration)
        button.configuration = configuration
        button.configurationUpdateHandler = updatePrimaryButtonBackground
        button.registerForTraitChanges([ThemePreset.self]) { (button: UIButton, _) in
            button.setNeedsUpdateConfiguration()
        }
    }

    @MainActor
    private static func updatePrimaryButtonBackground(_ button: UIButton) {
        guard var configuration = button.configuration else { return }
        let showsGradient = configuration.baseBackgroundColor == primary && button.isEnabled && !button.isHighlighted
        let image = showsGradient ? buttonBackground(for: button.traitCollection[ThemePreset.self]) : nil
        guard configuration.background.image != image else { return }
        configuration.background.image = image
        button.configuration = configuration
    }

    static func pill(fill: UIColor, foreground: UIColor) -> UIButton.Configuration {
        var configuration = UIButton.Configuration.filled()
        configuration.cornerStyle = .capsule
        configuration.baseBackgroundColor = fill
        configuration.baseForegroundColor = foreground
        configuration.background.strokeColor = outline
        configuration.background.strokeWidth = 1
        return configuration
    }

    static func rounded(_ font: UIFont) -> UIFont {
        guard let descriptor = font.fontDescriptor.withDesign(.rounded) else { return font }
        return UIFont(descriptor: descriptor, size: font.pointSize)
    }

    /// A caption font that follows the user's text size.
    static func captionFont(_ style: UIFont.TextStyle, weight: UIFont.Weight = .regular, italic: Bool = false) -> UIFont {
        // Start from the default-size font: UIFontMetrics applies the user's
        // text size, and starting from an already scaled font would scale twice.
        let base = UIFont.preferredFont(forTextStyle: style, compatibleWith: UITraitCollection(preferredContentSizeCategory: .large))
        var descriptor = base.fontDescriptor.addingAttributes([.traits: [UIFontDescriptor.TraitKey.weight: weight]])
        if italic, let slanted = descriptor.withSymbolicTraits(descriptor.symbolicTraits.union(.traitItalic)) {
            descriptor = slanted
        }
        let font = UIFont(descriptor: descriptor, size: base.pointSize)
        return UIFontMetrics(forTextStyle: style).scaledFont(for: weight == .semibold ? rounded(font) : font)
    }

    private static func adaptive(_ pair: @escaping @Sendable (ThemePreset.Palette) -> ThemePreset.Palette.Pair) -> UIColor {
        UIColor { traits in
            let colors = pair(traits[ThemePreset.self].palette)
            return color(traits.userInterfaceStyle == .dark ? colors.dark : colors.light)
        }
    }

    static func color(_ hex: UInt32) -> UIColor {
        UIColor(
            red: CGFloat((hex >> 16) & 255) / 255,
            green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255,
            alpha: 1
        )
    }
}
