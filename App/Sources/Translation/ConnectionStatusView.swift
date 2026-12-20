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
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            dot.widthAnchor.constraint(equalToConstant: 10),
            dot.heightAnchor.constraint(equalToConstant: 10),
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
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
        let (text, color) = Self.describe(status, speaking: speaking)
        label.numberOfLines = compact ? 1 : 0
        label.text = compact && status == .interrupted ? String(localized: "Mic paused", bundle: .appLanguage) : text
        dot.backgroundColor = color
        accessibilityValue = text
    }

    static func describe(_ status: SessionStatus, speaking: Bool = false) -> (String, UIColor) {
        if speaking, status == .listening {
            return (String(localized: "Speaking translation", bundle: .appLanguage), TranslationTheme.accent)
        }
        return switch status {
        case .idle: (String(localized: "Ready", bundle: .appLanguage), .systemGray)
        case .starting: (String(localized: "Connecting…", bundle: .appLanguage), .systemOrange)
        case .listening: (String(localized: "Listening", bundle: .appLanguage), .systemGreen)
        case .reconnecting: (String(localized: "Reconnecting…", bundle: .appLanguage), .systemOrange)
        case .waitingForNetwork: (String(localized: "Waiting for network…", bundle: .appLanguage), .systemRed)
        case .interrupted: (String(localized: "Paused while another app uses the microphone", bundle: .appLanguage), .systemOrange)
        case .finishing: (String(localized: "Finishing…", bundle: .appLanguage), .systemGray)
        }
    }
}
