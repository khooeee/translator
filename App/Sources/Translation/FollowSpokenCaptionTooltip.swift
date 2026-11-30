import UIKit

/// Small transient notice shown under the control that enabled following.
final class FollowSpokenCaptionTooltip: UIView {
    static let message = String(localized: "Following spoken caption")

    private let label = UILabel()
    private let insets = UIEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)

    init() {
        super.init(frame: .zero)
        label.text = Self.message
        label.font = TranslationTheme.captionFont(.footnote, weight: .semibold)
        label.textColor = TranslationTheme.accent
        label.textAlignment = .center
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: topAnchor, constant: insets.top),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -insets.bottom),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: insets.left),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -insets.right),
        ])
        backgroundColor = TranslationTheme.translated
        isUserInteractionEnabled = false
        layer.borderColor = TranslationTheme.outline.cgColor
        layer.borderWidth = 1
        layer.cornerRadius = 8
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.12
        layer.shadowRadius = 8
        layer.shadowOffset = CGSize(width: 0, height: 3)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func place(below anchor: UIView, in container: UIView) {
        let anchorFrame = anchor.convert(anchor.bounds, to: container)
        let edgePadding: CGFloat = 12
        let maxWidth = max(80, container.bounds.width - edgePadding * 2)
        let size = label.sizeThatFits(CGSize(width: maxWidth - insets.left - insets.right, height: .greatestFiniteMagnitude))
        let width = min(size.width + insets.left + insets.right, maxWidth)
        let height = size.height + insets.top + insets.bottom
        let x = min(max(edgePadding, anchorFrame.midX - width / 2), max(edgePadding, container.bounds.width - width - edgePadding))
        let y = anchorFrame.maxY + 8
        frame = CGRect(x: x, y: y, width: width, height: height)
    }
}
