import UIKit

/// The same two bubbles appear at full size on the empty screen and beside each theme.
@MainActor
enum TranslationArtwork {
    private static var images: [ThemePreset: UIImage] = [:]

    static func image(for preset: ThemePreset) -> UIImage {
        if let image = images[preset] { return image }
        let palette = preset.palette
        let primary = TranslationTheme.color(palette.primary)
        let tile = UIView(frame: CGRect(x: 0, y: 0, width: 132, height: 116))
        tile.layer.cornerRadius = 30
        tile.clipsToBounds = true
        let gradient = CAGradientLayer()
        gradient.frame = tile.bounds
        gradient.colors = [palette.artwork.start, palette.artwork.middle, palette.primary].map { TranslationTheme.color($0).cgColor }
        gradient.startPoint = CGPoint(x: 0, y: 1)
        gradient.endPoint = CGPoint(x: 1, y: 0)
        tile.layer.addSublayer(gradient)

        let original = SpeechBubbleView(tail: .leading, fill: .white.withAlphaComponent(0.32))
        original.frame = CGRect(x: 10, y: 15, width: 75, height: 60)
        let translated = SpeechBubbleView(tail: .trailing, fill: .white)
        translated.frame = CGRect(x: 47, y: 44, width: 75, height: 60)
        tile.semanticContentAttribute = .forceLeftToRight
        tile.addSubview(original)
        tile.addSubview(translated)

        for (text, bubble, color) in [("あ", original, UIColor.white), ("A", translated, primary)] {
            let label = UILabel(frame: bubble.bounds.offsetBy(dx: 0, dy: -4))
            label.text = text
            label.font = TranslationTheme.rounded(.systemFont(ofSize: 27, weight: .heavy))
            label.textColor = color
            label.textAlignment = .center
            bubble.addSubview(label)
        }

        let image = UIGraphicsImageRenderer(bounds: tile.bounds).image { context in
            tile.layer.render(in: context.cgContext)
        }
        images[preset] = image
        return image
    }
}
