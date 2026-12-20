import TranslatorCore
import UIKit

/// One person's half of Face to Face: their language as a heading, then the
/// conversation in that language with the newest turn at the bottom.
final class FaceToFaceHalf: UIView, UITableViewDelegate {
    let mode: LanguagePickerViewController.Mode
    var onChooseLanguage: (() -> Void)?
    var onCopy: ((String) -> Void)?

    private unowned let viewModel: TranslationViewModel
    private let heading = UIButton(configuration: .plain())
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let stack = UIStackView()
    private var laidOutHeight: CGFloat = 0
    private var dataSource: UITableViewDiffableDataSource<Int, PhraseID>!
    private var followsLatest = true

    /// The language this half reads in: From for the far half, To for the near one.
    var language: TranslationLanguage? {
        mode == .source ? viewModel.sourceLanguage : viewModel.targetLanguage
    }

    init(viewModel: TranslationViewModel, mode: LanguagePickerViewController.Mode) {
        self.viewModel = viewModel
        self.mode = mode
        super.init(frame: .zero)
        configureHeading()
        configureTable()

        stack.addArrangedSubview(heading)
        stack.addArrangedSubview(tableView)
        stack.axis = .vertical
        stack.spacing = 4
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            heading.heightAnchor.constraint(greaterThanOrEqualToConstant: 36),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    /// Keeps the newest turn in view when the half first appears or changes size.
    override func layoutSubviews() {
        super.layoutSubviews()
        stack.layoutIfNeeded()
        guard tableView.bounds.height != laidOutHeight else { return }
        laidOutHeight = tableView.bounds.height
        scrollToLatest(animated: false)
    }

    private func configureHeading() {
        var configuration = UIButton.Configuration.plain()
        configuration.baseForegroundColor = TranslationTheme.accent
        configuration.titleLineBreakMode = .byTruncatingTail
        configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
            var attributes = attributes
            attributes.font = TranslationTheme.rounded(.preferredFont(forTextStyle: .headline))
            return attributes
        }
        heading.configuration = configuration
        heading.accessibilityLabel = mode.title
        heading.addAction(UIAction { [weak self] _ in self?.onChooseLanguage?() }, for: .primaryActionTriggered)
    }

    private func configureTable() {
        tableView.register(FaceToFaceCell.self, forCellReuseIdentifier: FaceToFaceCell.reuseIdentifier)
        tableView.delegate = self
        tableView.allowsSelection = false
        tableView.backgroundColor = .clear
        tableView.separatorStyle = .none
        tableView.cellLayoutMarginsFollowReadableWidth = true
        tableView.contentInset = UIEdgeInsets(top: 4, left: 0, bottom: 8, right: 0)
        dataSource = UITableViewDiffableDataSource(tableView: tableView) { [weak self] tableView, indexPath, id in
            let cell = tableView.dequeueReusableCell(withIdentifier: FaceToFaceCell.reuseIdentifier, for: indexPath) as! FaceToFaceCell
            guard let self, let phrase = viewModel.phrase(for: id) else { return cell }
            let isSpeaking = viewModel.speaking == id
            cell.configure(with: FaceToFaceCaption(phrase: phrase, language: language), phrase: phrase,
                           isSpeaking: isSpeaking, spokenWord: isSpeaking ? viewModel.spokenWord : nil)
            cell.onCopy = { [weak self] text in self?.onCopy?(text) }
            return cell
        }
        dataSource.defaultRowAnimation = .fade
    }

    /// The language's name in that language, so each reader recognizes their own.
    func renderHeading() {
        let title: String
        if let language {
            let locale = Locale(identifier: language.localizationIdentifier)
            let name = language.name(in: locale)
            title = name.prefix(1).uppercased(with: locale) + name.dropFirst()
        } else {
            title = LanguagePickerViewController.autoDetectTitle
        }
        let canChange = viewModel.canChangeLanguages
        var configuration = heading.configuration
        configuration?.title = title
        configuration?.image = canChange
            ? UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold))
            : nil
        configuration?.imagePlacement = .trailing
        configuration?.imagePadding = 6
        heading.configuration = configuration
        heading.isUserInteractionEnabled = canChange
        heading.accessibilityValue = title
        heading.accessibilityTraits = canChange ? .button : .header
    }

    /// Redraws every turn, such as after the languages change.
    func reload() {
        var snapshot = NSDiffableDataSourceSnapshot<Int, PhraseID>()
        snapshot.appendSections([0])
        snapshot.appendItems(viewModel.phrases.map(\.id))
        followsLatest = true
        dataSource.applySnapshotUsingReloadData(snapshot) { [weak self] in self?.scrollToLatest(animated: false) }
    }

    func apply(_ changes: TranslationViewModel.PhraseChanges) {
        var snapshot = dataSource.snapshot()
        let structureChanged = !changes.inserted.isEmpty || !changes.removed.isEmpty
        if structureChanged || snapshot.numberOfSections == 0 {
            snapshot = NSDiffableDataSourceSnapshot()
            snapshot.appendSections([0])
            snapshot.appendItems(viewModel.phrases.map(\.id))
        }
        let updated = changes.updated.filter { snapshot.indexOfItem($0) != nil }
        if !updated.isEmpty {
            snapshot.reconfigureItems(updated)
        }
        let animate = structureChanged && !UIAccessibility.isReduceMotionEnabled
        dataSource.apply(snapshot, animatingDifferences: animate) { [weak self] in
            self?.scrollToLatest(animated: animate)
        }
    }

    func showSpokenWord(_ range: NSRange?, for id: PhraseID) {
        guard let indexPath = dataSource.indexPath(for: id) else { return }
        (tableView.cellForRow(at: indexPath) as? FaceToFaceCell)?.showSpokenWord(range)
    }

    private func scrollToLatest(animated: Bool) {
        // Before its first snapshot the table has no section, and asking for its rows throws.
        guard followsLatest, tableView.numberOfSections > 0 else { return }
        let rows = tableView.numberOfRows(inSection: 0)
        guard rows > 0 else { return }
        tableView.scrollToRow(at: IndexPath(row: rows - 1, section: 0), at: .bottom, animated: animated)
    }

    // MARK: Scrolling back

    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        followsLatest = false
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        updateFollowing()
    }

    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if !decelerate { updateFollowing() }
    }

    /// Back at the bottom means the reader wants to follow along again.
    private func updateFollowing() {
        let distanceFromBottom = tableView.contentSize.height - tableView.contentOffset.y
            - tableView.bounds.height + tableView.adjustedContentInset.bottom
        followsLatest = distanceFromBottom < 40
    }
}
