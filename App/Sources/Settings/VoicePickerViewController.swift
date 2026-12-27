import TranslatorCore
import UIKit

final class VoicePickerViewController: CanvasListViewController {
    private typealias Voice = InworldClient.Voice

    private struct Section {
        let title: String?
        /// A nil row means Use Default.
        let rows: [Voice?]
    }

    private let preference: SpeechVoicePreference
    private let preview: VoicePreviewPlayer
    private let search = ListSearch()
    private let language: TranslationLanguage?
    private let voices: [Voice]
    private var sections: [Section] = []
    private var filter = VoiceFilter()

    init(
        client: InworldClient,
        preference: SpeechVoicePreference,
        language: TranslationLanguage?,
        voices: [InworldClient.Voice],
        canPreview: @escaping () -> Bool
    ) {
        self.preference = preference
        self.language = language
        preview = VoicePreviewPlayer(client: client, canPlay: canPreview)
        // Pin the current choice within its group. Keep the catalog's alphabetical
        // order stable while the user tries different voices.
        let selectedID = preference.selection(for: language)
        self.voices = voices.sorted { $0.id == selectedID && $1.id != selectedID }
        super.init()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = language?.displayName ?? String(localized: "Default Voice", bundle: .appLanguage)
        search.install(on: self, placeholder: String(localized: "Search voices", bundle: .appLanguage)) { [weak self] in
            self?.renderCatalog()
        }
        preview.onChange = { [weak self] in self?.tableView.reloadData() }
        preview.onFailure = { [weak self] message in self?.showPreviewAlert(message) }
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
        preview.stop()
    }

    private func renderCatalog() {
        let query = search.query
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
        let isPreviewing = voice.id == preview.voiceID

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
            self?.preview.toggle(voice.id)
            return true
        }]
        return cell
    }

    private func makeAccessory(for voice: Voice, isSelected: Bool, isPreviewing: Bool) -> UIView {
        var configuration = UIButton.Configuration.plain()
        configuration.image = UIImage(systemName: isPreviewing ? "stop.circle.fill" : "play.circle",
                                      withConfiguration: UIImage.SymbolConfiguration(pointSize: 23))
        configuration.contentInsets = .zero
        let playButton = UIButton(configuration: configuration)
        playButton.isAccessibilityElement = false
        playButton.addAction(UIAction { [weak self] _ in self?.preview.toggle(voice.id) }, for: .primaryActionTriggered)

        let checkmark = UIImageView(image: UIImage(systemName: "checkmark"))
        checkmark.contentMode = .scaleAspectFit
        checkmark.isHidden = !isSelected
        let accessory = UIStackView(arrangedSubviews: [checkmark, playButton])
        accessory.alignment = .center
        accessory.spacing = 6
        accessory.frame = CGRect(x: 0, y: 0, width: isSelected ? 70 : 44, height: 44)
        NSLayoutConstraint.activate([
            playButton.heightAnchor.constraint(equalToConstant: 44),
            playButton.widthAnchor.constraint(equalToConstant: 44),
        ])
        return accessory
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let voice = sections[indexPath.section].rows[indexPath.row]
        preference.select(voice?.id, for: language)
        tableView.deselectRow(at: indexPath, animated: true)
        tableView.reloadData()
    }

    private func showPreviewAlert(_ message: String) {
        let presenter: UIViewController = presentedViewController === search.controller ? search.controller : self
        guard presenter.viewIfLoaded?.window != nil, presenter.presentedViewController == nil else { return }
        presenter.present(UIAlertController.notice(String(localized: "Voice Preview Unavailable", bundle: .appLanguage), message: message), animated: true)
    }
}
