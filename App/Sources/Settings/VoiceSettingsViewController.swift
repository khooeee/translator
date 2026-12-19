import TranslatorCore
import UIKit

/// Pick the default voice or customize one of the languages Translator speaks.
final class VoiceSettingsViewController: UITableViewController {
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
        super.init(style: .insetGrouped)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    deinit {
        catalogTask?.cancel()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = String(localized: "Voice", bundle: .appLanguage)
        navigationItem.largeTitleDisplayMode = .never
        tableView.backgroundColor = TranslationTheme.canvas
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
        var loading = UIContentUnavailableConfiguration.loading()
        loading.text = String(localized: "Loading voices…", bundle: .appLanguage)
        contentUnavailableConfiguration = loading
        catalogTask = Task { [weak self, client] in
            defer { self?.catalogTask = nil }
            do {
                let voices = try await client.listVoices()
                guard let self, !Task.isCancelled else { return }
                guard !voices.isEmpty else {
                    var empty = UIContentUnavailableConfiguration.empty()
                    empty.text = String(localized: "No Voices Available", bundle: .appLanguage)
                    empty.secondaryText = String(localized: "Inworld returned no voices for this API key.", bundle: .appLanguage)
                    self.contentUnavailableConfiguration = empty
                    return
                }
                self.voices = voices
                self.names = Dictionary(uniqueKeysWithValues: voices.map { ($0.id, $0.name) })
                self.contentUnavailableConfiguration = nil
                self.tableView.reloadData()
            } catch {
                self?.showLoadFailure(error as? ServiceError)
            }
        }
    }

    private func showLoadFailure(_ error: ServiceError?) {
        var configuration = UIContentUnavailableConfiguration.empty()
        configuration.text = String(localized: "Couldn’t Load Voices", bundle: .appLanguage)
        switch error {
        case .some(.notConfigured):
            configuration.secondaryText = String(localized: "Add your Inworld API key from the Translator menu.", bundle: .appLanguage)
        case .some(.unauthorized):
            configuration.secondaryText = String(localized: "Check your Inworld API key and its read permissions.", bundle: .appLanguage)
        default:
            configuration.secondaryText = String(localized: "Check your connection and try again.", bundle: .appLanguage)
        }
        configuration.button = .bordered()
        configuration.button.title = String(localized: "Try Again", bundle: .appLanguage)
        configuration.buttonProperties.primaryAction = UIAction { [weak self] _ in self?.loadVoices() }
        contentUnavailableConfiguration = configuration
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
