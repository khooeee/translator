import UIKit

final class TranslationEmptyView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)

        let artwork = UIImageView(image: TranslationArtwork.image(for: traitCollection[ThemePreset.self]))
        artwork.registerForTraitChanges([ThemePreset.self]) { (view: UIImageView, _) in
            view.image = TranslationArtwork.image(for: view.traitCollection[ThemePreset.self])
        }
        artwork.contentMode = .scaleAspectFit
        artwork.isAccessibilityElement = false

        let label = UILabel()
        label.text = String(localized: "Tap Converse to talk with someone, or Speech to follow a talk.", bundle: .appLanguage)
        label.font = TranslationTheme.rounded(.preferredFont(forTextStyle: .title3))
        label.adjustsFontForContentSizeCategory = true
        label.textColor = TranslationTheme.secondaryText
        label.textAlignment = .center
        label.numberOfLines = 0

        let stack = UIStackView(arrangedSubviews: [artwork, label])
        stack.axis = .vertical
        stack.spacing = 18
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        let artworkHeight = artwork.heightAnchor.constraint(equalToConstant: 116)
        artworkHeight.priority = .defaultHigh
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: readableContentGuide.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: readableContentGuide.trailingAnchor, constant: -12),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            stack.topAnchor.constraint(greaterThanOrEqualTo: topAnchor, constant: 4),
            artworkHeight,
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }
}
