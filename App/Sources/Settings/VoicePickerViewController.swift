import AVFAudio
import TranslatorCore
import UIKit

final class VoicePickerViewController: UITableViewController, UISearchResultsUpdating {
    private typealias Voice = InworldClient.Voice

    private struct Section {
        let title: String?
        /// A nil row means Use Default.
        let rows: [Voice?]
    }

    private let client: InworldClient
    private let preference: SpeechVoicePreference
    private let canPreview: () -> Bool
    private let search = UISearchController(searchResultsController: nil)
    private let previewCache = NSCache<NSString, NSData>()
    private let language: TranslationLanguage?
    private let voices: [Voice]
    private var sections: [Section] = []
    private var filter = VoiceFilter()
    private var previewTask: Task<Void, Never>?
    private var previewVoiceID: Voice.ID?
    private var player: AVAudioPlayer?

    init(
        client: InworldClient,
        preference: SpeechVoicePreference,
        language: TranslationLanguage?,
        voices: [InworldClient.Voice],
        canPreview: @escaping () -> Bool
    ) {
        self.client = client
        self.preference = preference
        self.language = language
        self.canPreview = canPreview
        // Pin the current choice within its group. Keep the catalog's alphabetical
        // order stable while the user tries different voices.
        let selectedID = preference.selection(for: language)
        self.voices = voices.sorted { $0.id == selectedID && $1.id != selectedID }
        super.init(style: .insetGrouped)
        previewCache.totalCostLimit = 8 * 1024 * 1024
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    deinit {
        previewTask?.cancel()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = language?.displayName ?? String(localized: "Default Voice", bundle: .appLanguage)
        navigationItem.largeTitleDisplayMode = .never
        tableView.backgroundColor = TranslationTheme.canvas
        search.searchBar.placeholder = String(localized: "Search voices", bundle: .appLanguage)
        search.searchResultsUpdater = self
        search.obscuresBackgroundDuringPresentation = false
        search.hidesNavigationBarDuringPresentation = false
        definesPresentationContext = true
        navigationItem.searchController = search
        navigationItem.hidesSearchBarWhenScrolling = false
        navigationItem.rightBarButtonItem = VoiceFilterMenu.makeButton(
            filter: { [weak self] in self?.filter ?? VoiceFilter() },
            voices: { [weak self] in self?.voices ?? [] },
            onChange: { [weak self] update in
                guard let self else { return }
                update(&self.filter)
                self.renderCatalog()
            }
        )
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "Voice")
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "Default")
        renderCatalog()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopPreview()
    }

    func updateSearchResults(for searchController: UISearchController) {
        renderCatalog()
    }

    private func renderCatalog() {
        let query = search.searchBar.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let filtered = voices.filter { voice in
            filter.matches(voice) && (query.isEmpty || voice.name.localizedStandardContains(query)
                || Self.languageName(for: voice)?.localizedStandardContains(query) == true)
        }

        sections = []
        if let language {
            if query.isEmpty && !filter.isActive {
                sections.append(Section(title: nil, rows: [nil]))
            }
            let matching = filtered.filter { language.matches($0.languageCode) }
            let others = filtered.filter { !language.matches($0.languageCode) }
            if !matching.isEmpty {
                sections.append(Section(title: language.displayName, rows: matching))
            }
            if !others.isEmpty {
                let title = matching.isEmpty ? nil : String(localized: "Other Voices", bundle: .appLanguage)
                sections.append(Section(title: title, rows: others))
            }
        } else {
            sections.append(Section(title: nil, rows: filtered))
        }
        contentUnavailableConfiguration = filtered.isEmpty ? UIContentUnavailableConfiguration.search() : nil
        tableView.reloadData()
    }

    private static func languageName(for voice: Voice) -> String? {
        voice.languageCode.flatMap { AppLanguage.current.locale.localizedString(forIdentifier: $0) }
    }

    override func numberOfSections(in tableView: UITableView) -> Int {
        sections.count
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        sections[section].title
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        sections[section].rows.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let selection = preference.selection(for: language)
        guard let voice = sections[indexPath.section].rows[indexPath.row] else {
            let cell = tableView.dequeueReusableCell(withIdentifier: "Default", for: indexPath)
            let defaultID = preference.defaultID
            var content = UIListContentConfiguration.valueCell()
            content.text = String(localized: "Use Default", bundle: .appLanguage)
            content.secondaryText = voices.first { $0.id == defaultID }?.name ?? defaultID
            cell.contentConfiguration = content
            cell.showsSelection(selection == nil)
            return cell
        }
        let cell = tableView.dequeueReusableCell(withIdentifier: "Voice", for: indexPath)
        let isSelected = voice.id == selection
        let isPreviewing = voice.id == previewVoiceID

        var content = UIListContentConfiguration.subtitleCell()
        content.text = voice.name
        content.secondaryText = Self.languageName(for: voice)
        cell.contentConfiguration = content
        cell.accessoryView = makeAccessory(for: voice, isSelected: isSelected, isPreviewing: isPreviewing)
        cell.showsSelection(isSelected, checkmark: false)
        let actionName = isPreviewing
            ? String(localized: "Stop preview for \(voice.name)", bundle: .appLanguage)
            : String(localized: "Preview \(voice.name)", bundle: .appLanguage)
        cell.accessibilityCustomActions = [UIAccessibilityCustomAction(name: actionName) { [weak self] _ in
            self?.togglePreview(of: voice)
            return true
        }]
        return cell
    }

    private func makeAccessory(for voice: Voice, isSelected: Bool, isPreviewing: Bool) -> UIView {
        var configuration = UIButton.Configuration.plain()
        configuration.image = UIImage(systemName: isPreviewing ? "stop.circle.fill" : "play.circle",
                                      withConfiguration: UIImage.SymbolConfiguration(pointSize: 23))
        configuration.contentInsets = .zero
        let preview = UIButton(configuration: configuration)
        preview.isAccessibilityElement = false
        preview.addAction(UIAction { [weak self] _ in self?.togglePreview(of: voice) }, for: .primaryActionTriggered)

        let checkmark = UIImageView(image: UIImage(systemName: "checkmark"))
        checkmark.contentMode = .scaleAspectFit
        checkmark.isHidden = !isSelected
        let accessory = UIStackView(arrangedSubviews: [checkmark, preview])
        accessory.alignment = .center
        accessory.spacing = 6
        accessory.frame = CGRect(x: 0, y: 0, width: isSelected ? 70 : 44, height: 44)
        NSLayoutConstraint.activate([
            preview.heightAnchor.constraint(equalToConstant: 44),
            preview.widthAnchor.constraint(equalToConstant: 44),
        ])
        return accessory
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let voice = sections[indexPath.section].rows[indexPath.row]
        preference.select(voice?.id, for: language)
        tableView.deselectRow(at: indexPath, animated: true)
        tableView.reloadData()
    }

    private func togglePreview(of voice: Voice) {
        if previewVoiceID == voice.id {
            stopPreview()
            return
        }
        guard canPreview() else {
            showPreviewAlert(String(localized: "Stop listening before playing a voice preview.", bundle: .appLanguage))
            return
        }
        stopPreview()
        previewVoiceID = voice.id
        tableView.reloadData()
        let cached = previewCache.object(forKey: voice.id as NSString) as Data?
        previewTask = Task { [weak self, client] in
            do {
                let data: Data
                if let cached {
                    data = cached
                } else {
                    data = try await client.voicePreview(id: voice.id)
                }
                guard let self, !Task.isCancelled else { return }
                self.previewTask = nil
                guard self.canPreview() else {
                    self.stopPreview()
                    return
                }
                try self.play(data)
                self.previewCache.setObject(data as NSData, forKey: voice.id as NSString, cost: data.count)
            } catch {
                guard let self, !Task.isCancelled else { return }
                self.stopPreview()
                self.showPreviewAlert(String(localized: "Try this voice again or choose another voice.", bundle: .appLanguage))
            }
        }
    }

    private func play(_ data: Data) throws {
        let player = try AVAudioPlayer(data: data)
        let audio = AVAudioSession.sharedInstance()
        try audio.setCategory(.playback, mode: .default, options: .mixWithOthers)
        try audio.setActive(true)
        self.player = player
        player.delegate = self
        guard player.play() else { throw ServiceError.invalidResponse }
    }

    private func stopPreview() {
        guard previewVoiceID != nil else { return }
        previewVoiceID = nil
        previewTask?.cancel()
        previewTask = nil
        if let player {
            player.stop()
            self.player = nil
            if canPreview() {
                try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            }
        }
        tableView.reloadData()
    }

    private func showPreviewAlert(_ message: String) {
        let presenter: UIViewController = presentedViewController === search ? search : self
        guard presenter.viewIfLoaded?.window != nil, presenter.presentedViewController == nil else { return }
        presenter.present(UIAlertController.notice(String(localized: "Voice Preview Unavailable", bundle: .appLanguage), message: message), animated: true)
    }
}

extension VoicePickerViewController: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let finishedPlayerID = ObjectIdentifier(player)
        Task { @MainActor [weak self] in
            guard let self, let currentPlayer = self.player, ObjectIdentifier(currentPlayer) == finishedPlayerID else { return }
            self.stopPreview()
            if !flag { self.showPreviewAlert(String(localized: "Try this voice again or choose another voice.", bundle: .appLanguage)) }
        }
    }
}
