import TranslatorCore
import UIKit

/// A colored dot and a short description of the connection.
final class ConnectionStatusView: UIView {
    private let dot = UIView()
    private let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        dot.layer.cornerRadius = 5
        dot.translatesAutoresizingMaskIntoConstraints = false
        label.font = .preferredFont(forTextStyle: .subheadline)
        label.textColor = TranslationTheme.secondaryText
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 0

        let stack = UIStackView(arrangedSubviews: [dot, label])
        stack.spacing = 8
        stack.alignment = .center
        addSubview(stack)
        stack.pinEdges(to: self)
        NSLayoutConstraint.activate([
            dot.widthAnchor.constraint(equalToConstant: 10),
            dot.heightAnchor.constraint(equalToConstant: 10),
        ])

        isAccessibilityElement = true
        accessibilityTraits = .updatesFrequently
        accessibilityLabel = String(localized: "Connection", bundle: .appLanguage)
        show(.idle)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func show(_ status: SessionStatus, speaking: Bool = false, compact: Bool = false) {
        let isSpeaking = speaking && status == .listening
        let text = isSpeaking ? String(localized: "Speaking translation", bundle: .appLanguage) : status.displayName
        label.numberOfLines = compact ? 1 : 0
        label.text = compact && !isSpeaking ? status.shortDisplayName : text
        dot.backgroundColor = isSpeaking ? TranslationTheme.accent : status.color
        accessibilityValue = text
    }
}
