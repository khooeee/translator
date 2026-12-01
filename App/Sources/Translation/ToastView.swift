import UIKit

/// Brief capsule message that fades in where it is placed, then dismisses itself.
final class ToastView: UIView {
    private let label = UILabel()
    private var dismissal: DispatchWorkItem?

    init() {
        super.init(frame: .zero)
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
        layer.borderColor = TranslationTheme.outline.cgColor
        layer.borderWidth = 1
        layer.cornerCurve = .continuous
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.12
        layer.shadowRadius = 8
        layer.shadowOffset = CGSize(width: 0, height: 3)
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: ToastView, _) in
            view.layer.borderColor = TranslationTheme.outline.cgColor
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = min(bounds.height / 2, 18)
    }

    /// Shows `message`, restarting the countdown if a toast is already up.
    func show(_ message: String, for duration: TimeInterval = 1.6) {
        label.text = message
        dismissal?.cancel()
        UIView.animate(withDuration: 0.2) { self.alpha = 1 }
        let dismissal = DispatchWorkItem { [weak self] in
            UIView.animate(withDuration: 0.3) { self?.alpha = 0 }
        }
        self.dismissal = dismissal
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: dismissal)
    }
}
