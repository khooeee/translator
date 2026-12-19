import TranslatorCore
import UIKit

/// Language choices above the conversation, with listening controls,
/// connection status, and microphone level at the bottom.
final class TranslationViewController: UIViewController {
    enum CaptionScrollMode {
        case latest
        case spoken
        case manual
    }

    let viewModel: TranslationViewModel
    let client: InworldClient
    let onAppLanguageChanged: () -> Void
    let openAPIKeySettings: () -> Void
    let openModelSettings: () -> Void
    let openVoiceSettings: () -> Void
    let openSpeedSettings: () -> Void
    let openThemeSettings: () -> Void
    let audioRouter: AudioRouter

    let statusView = ConnectionStatusView()
    let levelMeter = LevelMeterView()
    let sourceButton = UIButton(configuration: .tinted())
    let targetButton = UIButton(configuration: .tinted())
    let fileTitleButton = UIButton(configuration: .plain())
    let compactLanguageButton = UIButton(configuration: .plain())
    let tableView = UITableView(frame: .zero, style: .plain)
    let emptyView = TranslationEmptyView()
    let noticeView = NoticeView()
    let jumpButton = UIButton(configuration: .filled())
    let converseButton = UIButton(configuration: .filled())
    let speechButton = UIButton(configuration: .filled())
    let speakButton = UIButton(configuration: .gray())
    lazy var equalListeningButtonWidths = speechButton.widthAnchor.constraint(equalTo: converseButton.widthAnchor)
    let pictureInPicture = CaptionPictureInPicture.makeIfSupported()
    let routePicker = SystemRoutePicker()
    private(set) var usesCompactLayout = false
    var applyCompactLayout: ((Bool) -> Void)?

    var dataSource: UITableViewDiffableDataSource<Int, PhraseID>!
    var initialCaption: PhraseID?
    var captionScrollMode: CaptionScrollMode = .latest {
        didSet {
            if captionScrollMode != oldValue { followPill.setShown(captionScrollMode == .spoken) }
        }
    }
    /// Paragraphs of the reading view showing their original in full.
    var revealedOriginals = Set<PhraseID>()
    let followPill = StatusPill(text: String(localized: "Following spoken caption", bundle: .appLanguage))

    init(
        viewModel: TranslationViewModel,
        audioRouter: AudioRouter,
        client: InworldClient,
        onAppLanguageChanged: @escaping () -> Void,
        openAPIKeySettings: @escaping () -> Void,
        openModelSettings: @escaping () -> Void,
        openVoiceSettings: @escaping () -> Void,
        openSpeedSettings: @escaping () -> Void,
        openThemeSettings: @escaping () -> Void
    ) {
        self.viewModel = viewModel
        self.audioRouter = audioRouter
        self.client = client
        self.onAppLanguageChanged = onAppLanguageChanged
        self.openAPIKeySettings = openAPIKeySettings
        self.openModelSettings = openModelSettings
        self.openVoiceSettings = openVoiceSettings
        self.openSpeedSettings = openSpeedSettings
        self.openThemeSettings = openThemeSettings
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    // MARK: Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        title = String(localized: "Translator", bundle: .appLanguage)
        view.backgroundColor = TranslationTheme.canvas
        configureNavigationItems()
        configureHeader()
        configureTable()
        configureNotice()
        configureButtons()
        layout()
        configureFollowSpokenCaption()
        bindViewModel()
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        let compact = traitCollection.userInterfaceIdiom == .phone && view.bounds.width > view.bounds.height
        guard compact != usesCompactLayout else { return }
        usesCompactLayout = compact
        applyCompactLayout?(compact)
        renderLanguages()
        renderListeningButtons()
        renderConnectionStatus()
    }

    override func viewWillTransition(to size: CGSize, with coordinator: any UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        guard traitCollection.userInterfaceIdiom == .phone else { return }
        coordinator.animate(alongsideTransition: nil) { [weak self] _ in
            self?.scrollToFollowedCaption(animateLatest: false)
        }
    }
}
