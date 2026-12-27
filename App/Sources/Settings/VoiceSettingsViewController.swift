import TranslatorCore
import UIKit

/// Pick the default voice or customize one of the languages Translator speaks.
final class VoiceSettingsViewController: CanvasListViewController {
    private let client: InworldClient
    private let preference: SpeechVoicePreference
    private let canPreview: () -> Bool
    private let sections: [[TranslationLanguage?]]
    private var catalogTask: Task<Void, Never>?
    private var voices: [InworldClient.Voice] = []
    private var names: [InworldClient.Voice.ID: String] = [:]

    init(
        client: InworldClient,
        preference: SpeechVoicePreference,
        source: TranslationLanguage?,
        target: TargetLanguage,
        canPreview: @escaping () -> Bool
    ) {
        self.client = client
        self.preference = preference
        self.canPreview = canPreview
        var current = [target]
        if let source, source != target { current.insert(source, at: 0) }
        let others = TranslationLanguage.allCases
            .filter { !current.contains($0) }
            .sorted { $0.displayName.compare($1.displayName, locale: AppLanguage.current.locale) == .orderedAscending }
        sections = [[nil], current, others]
        super.init()
    }

    deinit {
        catalogTask?.cancel()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = SettingsScreen.voice.title
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "Language")
        loadVoices()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // Changing the default can affect every row.
        tableView.reloadData()
    }

    /// Share one catalog across the overview and all its pickers.
    private func loadVoices() {
        guard catalogTask == nil else { return }
        contentUnavailableConfiguration = UIContentUnavailableConfiguration.loading(String(localized: "Loading voices…", bundle: .appLanguage))
        catalogTask = Task { [weak self, client] in
            defer { self?.catalogTask = nil }
            do {
                let voices = try await client.listVoices()
                guard let self, !Task.isCancelled else { return }
                guard !voices.isEmpty else {
                    self.contentUnavailableConfiguration = UIContentUnavailableConfiguration.message(
                        String(localized: "No Voices Available", bundle: .appLanguage),
                        detail: String(localized: "Inworld returned no voices for this API key.", bundle: .appLanguage)
                    )
                    return
                }
                self.voices = voices
                self.names = Dictionary(uniqueKeysWithValues: voices.map { ($0.id, $0.name) })
                self.contentUnavailableConfiguration = nil
                self.tableView.reloadData()
            } catch {
                self?.contentUnavailableConfiguration = UIContentUnavailableConfiguration.loadFailure(
                    String(localized: "Couldn’t Load Voices", bundle: .appLanguage), error: error
                ) { [weak self] in
                    self?.loadVoices()
                }
            }
        }
    }

    override func numberOfSections(in tableView: UITableView) -> Int {
        voices.isEmpty ? 0 : sections.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        sections[section].count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "Language", for: indexPath)
        let language = sections[indexPath.section][indexPath.row]
        let selection = preference.selection(for: language)
        let id = selection ?? preference.defaultID
        let name = names[id] ?? id
        var content = UIListContentConfiguration.valueCell()
        content.text = language?.displayName ?? String(localized: "Default Voice", bundle: .appLanguage)
        content.secondaryText = selection == nil ? String(localized: "\(name) (Default)", bundle: .appLanguage) : name
        content.secondaryTextProperties.numberOfLines = 0
        cell.contentConfiguration = content
        cell.accessoryType = .disclosureIndicator
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let picker = VoicePickerViewController(
            client: client,
            preference: preference,
            language: sections[indexPath.section][indexPath.row],
            voices: voices,
            canPreview: canPreview
        )
        navigationController?.pushViewController(picker, animated: true)
    }
}
