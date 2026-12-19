import UIKit

/// A saved file's title can be an entire caption. The button expands it
/// independently of the row tap that opens the file.
final class ConversationLibraryCell: UITableViewCell {
    static let reuseIdentifier = "File"
    private static let previewLines = 3

    private let nameLabel = UILabel()
    private let summaryLabel = UILabel()
    private let detailLabel = UILabel()
    private let toggleButton = UIButton(type: .system)
    private lazy var buttonSpacing = detailLabel.trailingAnchor.constraint(
        lessThanOrEqualTo: toggleButton.leadingAnchor, constant: -8
    )
    private var onToggle: (() -> Void)?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        isAccessibilityElement = true
        nameLabel.font = UIFontMetrics(forTextStyle: .body).scaledFont(
            for: TranslationTheme.rounded(.systemFont(ofSize: 17))
        )
        nameLabel.adjustsFontForContentSizeCategory = true
        summaryLabel.text = String(localized: "Summary", bundle: .appLanguage)
        summaryLabel.font = TranslationTheme.captionFont(.caption1, weight: .semibold)
        summaryLabel.adjustsFontForContentSizeCategory = true
        summaryLabel.textColor = TranslationTheme.accent
        summaryLabel.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        summaryLabel.setContentCompressionResistancePriority(UILayoutPriority(999), for: .horizontal)
        let titleRow = UIStackView(arrangedSubviews: [nameLabel, summaryLabel])
        Self.layoutTitle(titleRow)
        titleRow.registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (row: UIStackView, _) in
            Self.layoutTitle(row)
        }

        detailLabel.font = .preferredFont(forTextStyle: .footnote)
        detailLabel.adjustsFontForContentSizeCategory = true
        detailLabel.textColor = TranslationTheme.secondaryText

        toggleButton.titleLabel?.font = .preferredFont(forTextStyle: .footnote)
        toggleButton.titleLabel?.adjustsFontForContentSizeCategory = true
        toggleButton.contentHorizontalAlignment = .trailing
        toggleButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        toggleButton.addAction(UIAction { [weak self] _ in self?.onToggle?() }, for: .primaryActionTriggered)

        for view in [titleRow, detailLabel, toggleButton] {
            view.translatesAutoresizingMaskIntoConstraints = false
            contentView.addSubview(view)
        }
        let margins = contentView.layoutMarginsGuide
        NSLayoutConstraint.activate([
            titleRow.topAnchor.constraint(equalTo: margins.topAnchor),
            titleRow.leadingAnchor.constraint(equalTo: margins.leadingAnchor),
            titleRow.trailingAnchor.constraint(equalTo: margins.trailingAnchor),
            detailLabel.topAnchor.constraint(equalTo: titleRow.bottomAnchor, constant: 3),
            detailLabel.leadingAnchor.constraint(equalTo: margins.leadingAnchor),
            detailLabel.trailingAnchor.constraint(lessThanOrEqualTo: margins.trailingAnchor),
            detailLabel.bottomAnchor.constraint(equalTo: margins.bottomAnchor),
            toggleButton.trailingAnchor.constraint(equalTo: margins.trailingAnchor),
            toggleButton.centerYAnchor.constraint(equalTo: detailLabel.centerYAnchor),
            toggleButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 44),
            toggleButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    private static func layoutTitle(_ row: UIStackView) {
        let stacked = row.traitCollection.preferredContentSizeCategory.isAccessibilityCategory
        row.axis = stacked ? .vertical : .horizontal
        row.alignment = stacked ? .fill : .firstBaseline
        row.spacing = stacked ? 3 : 8
    }

    func configure(title: String, subtitle: String, hasSummary: Bool, expanded: Bool, onToggle: @escaping () -> Void) {
        self.onToggle = onToggle
        nameLabel.text = title
        summaryLabel.isHidden = !hasSummary
        nameLabel.numberOfLines = expanded ? 0 : Self.previewLines
        nameLabel.lineBreakMode = expanded ? .byWordWrapping : .byTruncatingTail
        detailLabel.text = subtitle
        toggleButton.setTitle(expanded ? String(localized: "Less", bundle: .appLanguage) : String(localized: "More", bundle: .appLanguage), for: .normal)
        accessibilityLabel = "\(title), \(subtitle)"
        accessibilityValue = hasSummary ? String(localized: "Has summary", bundle: .appLanguage) : String(localized: "No summary", bundle: .appLanguage)
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // The summary label can reduce the width available for the title.
        let width = nameLabel.bounds.width
        guard width > 0 else { return }
        let bounds = CGRect(x: 0, y: 0, width: width, height: .greatestFiniteMagnitude)
        let preview = nameLabel.textRect(forBounds: bounds, limitedToNumberOfLines: Self.previewLines)
        let full = nameLabel.textRect(forBounds: bounds, limitedToNumberOfLines: 0)
        let overflows = full.height > preview.height
        toggleButton.isHidden = !overflows
        buttonSpacing.isActive = overflows
        let actionName = overflows ? toggleButton.currentTitle : nil
        guard accessibilityCustomActions?.first?.name != actionName else { return }
        accessibilityCustomActions = actionName.map { name in
            [UIAccessibilityCustomAction(name: name) { [weak self] _ in
                self?.onToggle?()
                return true
            }]
        }
    }
}
