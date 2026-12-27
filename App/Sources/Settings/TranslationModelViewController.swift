import TranslatorCore
import UIKit

/// The chat model translations are requested on, from Inworld's catalog.
final class TranslationModelViewController: CanvasListViewController {
    private typealias Model = InworldClient.Model

    private enum CatalogState {
        case loading
        case loaded
        case failed(any Error)
    }

    private let client: InworldClient
    private let preference: TranslationModelPreference
    private let search = ListSearch()
    private var catalogState = CatalogState.loading
    private var models: [Model] = []
    private var visibleModels: [Model] = []
    /// The model pinned above the list. It is captured on entry so choosing a
    /// new model leaves the rows where they are instead of jumping to the top.
    private var pinnedModelID: String?

    init(client: InworldClient, preference: TranslationModelPreference) {
        self.client = client
        self.preference = preference
        super.init()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = SettingsScreen.model.title
        search.install(on: self, placeholder: String(localized: "Search models", bundle: .appLanguage)) { [weak self] in
            self?.renderCatalog()
        }
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "Model")
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "Recommended")
        loadModels()
    }

    private func loadModels() {
        catalogState = .loading
        renderCatalog()
        Task { [weak self, client] in
            do {
                let models = try await client.listModels()
                guard let self, !Task.isCancelled else { return }
                self.models = models
                self.pinnedModelID = self.pinnedModelID ?? self.selectedID
                self.catalogState = .loaded
                self.renderCatalog()
            } catch {
                guard let self, !Task.isCancelled else { return }
                self.catalogState = .failed(error)
                self.renderCatalog()
            }
        }
    }

    private var selectedID: String {
        preference.id ?? InworldClient.Configuration.defaultTranslationModel
    }

    private func renderCatalog() {
        let selectedID = self.selectedID
        let query = search.query
        let pool = (preference.recommendedOnly ? models.filter(\.isRecommended) : models)
            .filter { model in
                query.isEmpty
                    || model.name.localizedStandardContains(query)
                    || model.provider.localizedStandardContains(query)
                    || model.id.localizedStandardContains(query)
            }
        let pinnedID = pinnedModelID ?? selectedID
        visibleModels = pool.sorted {
            let lhsPinned = $0.id == pinnedID
            let rhsPinned = $1.id == pinnedID
            if lhsPinned != rhsPinned { return lhsPinned }
            let order = $0.name.localizedStandardCompare($1.name)
            return order == .orderedSame ? $0.id < $1.id : order == .orderedAscending
        }
        contentUnavailableConfiguration = unavailableContent(isSearching: !query.isEmpty)
        tableView.reloadData()
    }

    /// What to show in place of the list, if anything.
    private func unavailableContent(isSearching: Bool) -> UIContentUnavailableConfiguration? {
        switch catalogState {
        case .loading:
            .loading(String(localized: "Loading models…", bundle: .appLanguage))
        case .loaded where models.isEmpty:
            .message(
                String(localized: "No Models Available", bundle: .appLanguage),
                detail: String(localized: "Inworld returned no chat models for this API key.", bundle: .appLanguage)
            )
        case .loaded where visibleModels.isEmpty && isSearching:
            .search()
        case .loaded where visibleModels.isEmpty:
            .message(
                String(localized: "No Recommended Models", bundle: .appLanguage),
                detail: String(localized: "None of the recommended models are offered for this API key.", bundle: .appLanguage)
            )
            .button(String(localized: "Show All Models", bundle: .appLanguage)) { [weak self] in
                self?.preference.setRecommendedOnly(false)
                self?.renderCatalog()
            }
        case .loaded:
            nil
        case .failed(let error):
            .loadFailure(String(localized: "Couldn’t Load Models", bundle: .appLanguage), error: error) { [weak self] in
                self?.loadModels()
            }
        }
    }

    override func numberOfSections(in tableView: UITableView) -> Int {
        2
    }

    private static let modelsSection = 1

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        section == Self.modelsSection ? visibleModels.count : 1
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard indexPath.section == Self.modelsSection else { return recommendedCell(tableView, at: indexPath) }
        let cell = tableView.dequeueReusableCell(withIdentifier: "Model", for: indexPath)
        let model = visibleModels[indexPath.row]
        var content = UIListContentConfiguration.subtitleCell()
        content.text = model.name
        content.secondaryText = [model.provider, model.priceSummary].compactMap { $0 }.joined(separator: "\n")
        content.secondaryTextProperties.numberOfLines = 0
        cell.contentConfiguration = content
        cell.showsSelection(model.id == selectedID)
        return cell
    }

    /// The "Recommended only" switch above the model list.
    private func recommendedCell(_ tableView: UITableView, at indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "Recommended", for: indexPath)
        var content = UIListContentConfiguration.cell()
        content.text = String(localized: "Recommended", bundle: .appLanguage)
        cell.contentConfiguration = content
        let toggle = UISwitch()
        toggle.isOn = preference.recommendedOnly
        toggle.accessibilityLabel = String(localized: "Recommended models only", bundle: .appLanguage)
        toggle.addAction(UIAction { [weak self, weak toggle] _ in
            guard let self, let toggle else { return }
            self.preference.setRecommendedOnly(toggle.isOn)
            self.renderCatalog()
        }, for: .valueChanged)
        cell.accessoryView = toggle
        cell.selectionStyle = .none
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        guard indexPath.section == Self.modelsSection else { return }
        let model = visibleModels[indexPath.row]
        preference.select(model.id)
        tableView.deselectRow(at: indexPath, animated: true)
        renderCatalog()
        UIAccessibility.announce(String(localized: "Model \(model.name)", bundle: .appLanguage))
    }
}
