import UIKit

/// Capsule label floating over content that shows an ongoing state for as long as it lasts.
final class StatusPill: UIView {
    private let label = UILabel()

    init(text: String) {
        super.init(frame: .zero)
        label.text = text
        label.font = TranslationTheme.captionFont(.footnote, weight: .semibold)
        label.textColor = TranslationTheme.accent
        label.textAlignment = .center
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
        ])
        backgroundColor = TranslationTheme.translated
        alpha = 0
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        updateBorderColor()
        layer.borderWidth = 1
        layer.cornerCurve = .continuous
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.12
        layer.shadowRadius = 8
        layer.shadowOffset = CGSize(width: 0, height: 3)
        registerForTraitChanges([ThemePreset.self, UITraitUserInterfaceStyle.self]) { (view: StatusPill, _) in
            view.updateBorderColor()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    private func updateBorderColor() {
        layer.borderColor = TranslationTheme.outline.resolvedColor(with: traitCollection).cgColor
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = min(bounds.height / 2, 18)
    }

    /// Fades in or out; stays put until told otherwise.
    func setShown(_ shown: Bool) {
        UIView.animate(withDuration: shown ? 0.2 : 0.3) { self.alpha = shown ? 1 : 0 }
    }
}
