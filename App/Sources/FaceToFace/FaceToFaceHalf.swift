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
    private var dataSource: CaptionDataSource!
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
        addSubview(stack)
        stack.pinEdges(to: self, insets: NSDirectionalEdgeInsets(top: 8, leading: 0, bottom: 0, trailing: 0))
        heading.heightAnchor.constraint(greaterThanOrEqualToConstant: 36).isActive = true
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
        configuration.titleTextAttributesTransformer = .font(TranslationTheme.rounded(.preferredFont(forTextStyle: .headline)))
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
        dataSource = CaptionDataSource(tableView: tableView) { [weak self] tableView, indexPath, id in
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
        if canChange {
            configuration?.addChevron()
        } else {
            configuration?.image = nil
        }
        heading.configuration = configuration
        heading.isUserInteractionEnabled = canChange
        heading.accessibilityValue = title
        heading.accessibilityTraits = canChange ? .button : .header
    }

    /// Redraws every turn, such as after the languages change.
    func reload() {
        followsLatest = true
        dataSource.reload(viewModel.phrases) { [weak self] in self?.scrollToLatest(animated: false) }
    }

    func apply(_ changes: TranslationViewModel.PhraseChanges) {
        dataSource.apply(changes, to: viewModel.phrases) { [weak self] animated in
            self?.scrollToLatest(animated: animated)
        }
    }

    func showSpokenWord(_ range: NSRange?, for id: PhraseID) {
        guard let indexPath = dataSource.indexPath(for: id) else { return }
        (tableView.cellForRow(at: indexPath) as? FaceToFaceCell)?.showSpokenWord(range)
    }

    private func scrollToLatest(animated: Bool) {
        if followsLatest { tableView.scrollToLatestRow(animated: animated) }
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
        followsLatest = tableView.isNearBottom
    }
}
