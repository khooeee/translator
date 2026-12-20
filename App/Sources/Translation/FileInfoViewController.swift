import UIKit

/// The open file's full, selectable title and a snapshot of its details.
final class FileInfoViewController: UIViewController {
    private let content = UIStackView()
    private let rows = UIStackView()
    private var compactHeight: CGFloat = 340

    var compactDetent: UISheetPresentationController.Detent {
        .custom { [weak self] context in
            guard let self else { return nil }
            return min(compactHeight, context.maximumDetentValue * 0.8)
        }
    }

    init?(viewModel: TranslationViewModel) {
        guard let url = viewModel.openFileURL, let name = viewModel.openFileTitle else { return nil }
        super.init(nibName: nil, bundle: nil)
        title = String(localized: "File Info", bundle: .appLanguage)
        navigationItem.rightBarButtonItem = UIBarButtonItem(systemItem: .close, primaryAction: UIAction { [weak self] _ in
            self?.dismiss(animated: true)
        })

        addName(name)
        let modeIcon = viewModel.mode == .conversation ? "bubble.left.and.bubble.right" : "waveform"
        addRow(String(localized: "Mode", bundle: .appLanguage), value: viewModel.mode.displayName, icon: modeIcon)
        addRow(String(localized: "Captions", bundle: .appLanguage), value: viewModel.archive.captionCount.formatted(.number.locale(AppLanguage.current.locale)), icon: "captions.bubble")
        // The document keeps its original save date even when overwritten.
        if let modified = try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate {
            addRow(String(localized: "Last saved", bundle: .appLanguage), value: modified.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened, locale: AppLanguage.current.locale)), icon: "clock")
        }
        if viewModel.hasUnsavedChanges {
            addRow(String(localized: "Status", bundle: .appLanguage), value: String(localized: "Unsaved changes", bundle: .appLanguage), icon: "pencil", highlighted: true)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func loadView() {
        let scroll = UIScrollView()
        scroll.backgroundColor = TranslationTheme.canvas
        scroll.contentInsetAdjustmentBehavior = .always
        view = scroll

        rows.axis = .vertical
        rows.backgroundColor = TranslationTheme.translated
        rows.layer.cornerRadius = 18
        rows.layer.cornerCurve = .continuous
        content.addArrangedSubview(rows)
        content.axis = .vertical
        content.spacing = 20
        content.isLayoutMarginsRelativeArrangement = true
        content.insetsLayoutMarginsFromSafeArea = false
        content.directionalLayoutMargins = .init(top: 12, leading: 20, bottom: 20, trailing: 20)
        content.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(content)
        let guide = scroll.contentLayoutGuide
        NSLayoutConstraint.activate([
            content.leadingAnchor.constraint(equalTo: guide.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: guide.trailingAnchor),
            content.topAnchor.constraint(equalTo: guide.topAnchor),
            content.bottomAnchor.constraint(equalTo: guide.bottomAnchor),
            content.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor),
        ])
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // Fit short titles, leaving long captions room to expand and scroll.
        let height = ceil(content.bounds.height + view.safeAreaInsets.top)
        guard content.bounds.height > 0, height != compactHeight else { return }
        compactHeight = height
        navigationController?.sheetPresentationController?.invalidateDetents()
    }

    private func addName(_ name: String) {
        let label = UILabel()
        label.text = String(localized: "Name", bundle: .appLanguage)
        label.font = TranslationTheme.captionFont(.subheadline, weight: .semibold)
        label.textColor = TranslationTheme.accent
        label.adjustsFontForContentSizeCategory = true

        let text = UITextView()
        text.isEditable = false
        text.isScrollEnabled = false
        text.textContainerInset = .zero
        text.textContainer.lineFragmentPadding = 0
        text.backgroundColor = .clear
        text.textColor = .label
        text.font = TranslationTheme.captionFont(.title3, weight: .semibold)
        text.adjustsFontForContentSizeCategory = true
        text.text = name

        content.addArrangedSubview(label)
        content.setCustomSpacing(4, after: label)
        content.addArrangedSubview(text)
    }

    private func addRow(_ label: String, value: String, icon: String, highlighted: Bool = false) {
        var configuration = UIListContentConfiguration.valueCell()
        configuration.directionalLayoutMargins = .init(top: 14, leading: 16, bottom: 14, trailing: 16)
        configuration.image = UIImage(systemName: icon)
        configuration.imageProperties.tintColor = TranslationTheme.accent
        configuration.imageProperties.preferredSymbolConfiguration = .init(textStyle: .subheadline)
        configuration.imageToTextPadding = 10
        configuration.text = label
        configuration.textProperties.font = .preferredFont(forTextStyle: .subheadline)
        configuration.textProperties.color = TranslationTheme.secondaryText
        configuration.textProperties.numberOfLines = 0
        configuration.secondaryText = value
        configuration.secondaryTextProperties.font = TranslationTheme.captionFont(.subheadline, weight: .medium)
        configuration.secondaryTextProperties.color = highlighted ? TranslationTheme.accent : .label
        configuration.secondaryTextProperties.numberOfLines = 0

        let row = UIListContentView(configuration: configuration)
        row.isAccessibilityElement = true
        row.accessibilityLabel = label
        row.accessibilityValue = value
        if !rows.arrangedSubviews.isEmpty, let text = row.textLayoutGuide {
            let divider = UIView()
            divider.backgroundColor = TranslationTheme.outline
            divider.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(divider)
            NSLayoutConstraint.activate([
                divider.topAnchor.constraint(equalTo: row.topAnchor),
                divider.leadingAnchor.constraint(equalTo: text.leadingAnchor),
                divider.trailingAnchor.constraint(equalTo: row.layoutMarginsGuide.trailingAnchor),
                divider.heightAnchor.constraint(equalToConstant: 0.5),
            ])
        }
        rows.addArrangedSubview(row)
    }
}
