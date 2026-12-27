import TranslatorCore
import UIKit

/// A message about why listening stopped or degraded, with an optional fix.
final class NoticeView: UIView {
    private let label = UILabel()
    private let actionButton = UIButton(configuration: .borderless())
    private let closeButton = UIButton(configuration: .plain())

    var onAction: (() -> Void)?
    var onDismiss: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = TranslationTheme.original
        layer.cornerRadius = 20
        layer.cornerCurve = .continuous

        label.font = .preferredFont(forTextStyle: .subheadline)
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 0

        actionButton.configuration?.contentInsets = .zero
        actionButton.titleLabel?.adjustsFontForContentSizeCategory = true
        actionButton.contentHorizontalAlignment = .leading
        actionButton.addAction(UIAction { [weak self] _ in self?.onAction?() }, for: .primaryActionTriggered)

        closeButton.configuration?.image = UIImage(systemName: "xmark.circle.fill")
        closeButton.configuration?.baseForegroundColor = TranslationTheme.secondaryText
        closeButton.accessibilityLabel = String(localized: "Dismiss", bundle: .appLanguage)
        closeButton.addAction(UIAction { [weak self] _ in self?.onDismiss?() }, for: .primaryActionTriggered)
        closeButton.setContentHuggingPriority(.required, for: .horizontal)

        let text = UIStackView(arrangedSubviews: [label, actionButton])
        text.axis = .vertical
        text.spacing = 4
        text.alignment = .leading
        let row = UIStackView(arrangedSubviews: [text, closeButton])
        row.spacing = 8
        row.alignment = .top
        addSubview(row)
        row.pinEdges(to: self, insets: NSDirectionalEdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 8))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func show(_ notice: TranslationViewModel.Notice) {
        label.text = notice.message
        actionButton.configuration?.title = notice.action?.title
        actionButton.isHidden = notice.action == nil
    }
}
