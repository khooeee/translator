import TranslatorCore
import UIKit

/// Search Inworld's chat models for live translation or a summary.
final class ModelPickerViewController: UITableViewController, UISearchResultsUpdating {
    typealias Model = InworldClient.Model

    private enum CatalogState {
        case loading
        case loaded
        case failed(ServiceError?)
    }

    private let catalog: () async throws -> [Model]
    private let preference: ModelPreference
    private let onSelect: (Model) -> Void
    private var selectedID: String
    private let search = UISearchController(searchResultsController: nil)
    private var catalogState = CatalogState.loading
    private var models: [Model] = []
    private var visibleModels: [Model] = []
    /// The model pinned above the list. It is captured on entry so choosing a
    /// new model leaves the rows where they are instead of jumping to the top.
    private let pinnedModelID: String

    init(
        preference: ModelPreference,
        selectedID: String,
        catalog: @escaping () async throws -> [Model],
        onSelect: @escaping (Model) -> Void
    ) {
        self.preference = preference
        self.selectedID = selectedID
        pinnedModelID = selectedID
        self.catalog = catalog
        self.onSelect = onSelect
        super.init(style: .insetGrouped)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = String(localized: "Model", bundle: .appLanguage)
        navigationItem.largeTitleDisplayMode = .never
        tableView.backgroundColor = TranslationTheme.canvas
        search.searchBar.placeholder = String(localized: "Search models", bundle: .appLanguage)
        search.searchResultsUpdater = self
        search.obscuresBackgroundDuringPresentation = false
        search.hidesNavigationBarDuringPresentation = false
        definesPresentationContext = true
        navigationItem.searchController = search
        navigationItem.hidesSearchBarWhenScrolling = false
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "Model")
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "Recommended")
        loadModels()
    }

    private func loadModels() {
        catalogState = .loading
        renderCatalog()
        Task { [weak self, catalog] in
            do {
                let models = try await catalog()
                guard let self, !Task.isCancelled else { return }
                self.models = models
                self.catalogState = .loaded
                self.renderCatalog()
            } catch {
                guard let self, !Task.isCancelled else { return }
                self.catalogState = .failed(error as? ServiceError)
                self.renderCatalog()
            }
        }
    }

    func updateSearchResults(for searchController: UISearchController) {
        renderCatalog()
    }

    private func renderCatalog() {
        let query = search.searchBar.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let pool = (preference.recommendedOnly ? models.filter { preference.isRecommended($0) } : models)
            .filter { model in
                query.isEmpty
                    || model.name.localizedStandardContains(query)
                    || preference.name(for: model).localizedStandardContains(query)
                    || model.provider.localizedStandardContains(query)
                    || model.id.localizedStandardContains(query)
            }
        visibleModels = pool.sorted {
            let lhsPinned = $0.id == pinnedModelID
            let rhsPinned = $1.id == pinnedModelID
            if lhsPinned != rhsPinned { return lhsPinned }
            let order = $0.name.localizedStandardCompare($1.name)
            return order == .orderedSame ? $0.id < $1.id : order == .orderedAscending
        }
        switch catalogState {
        case .loading:
            var configuration = UIContentUnavailableConfiguration.loading()
            configuration.text = String(localized: "Loading models…", bundle: .appLanguage)
            contentUnavailableConfiguration = configuration
        case .loaded where models.isEmpty:
            var configuration = UIContentUnavailableConfiguration.empty()
            configuration.text = String(localized: "No Models Available", bundle: .appLanguage)
            configuration.secondaryText = String(localized: "Inworld returned no chat models for this API key.", bundle: .appLanguage)
            contentUnavailableConfiguration = configuration
        case .loaded where visibleModels.isEmpty && !query.isEmpty:
            contentUnavailableConfiguration = UIContentUnavailableConfiguration.search()
        case .loaded where visibleModels.isEmpty:
            var configuration = UIContentUnavailableConfiguration.empty()
            configuration.text = String(localized: "No Recommended Models", bundle: .appLanguage)
            configuration.secondaryText = String(localized: "None of the recommended models are offered for this API key.", bundle: .appLanguage)
            configuration.button = .bordered()
            configuration.button.title = String(localized: "Show All Models", bundle: .appLanguage)
            configuration.buttonProperties.primaryAction = UIAction { [weak self] _ in
                self?.preference.setRecommendedOnly(false)
                self?.renderCatalog()
            }
            contentUnavailableConfiguration = configuration
        case .loaded:
            contentUnavailableConfiguration = nil
        case .failed(let error):
            var configuration = UIContentUnavailableConfiguration.empty()
            configuration.text = String(localized: "Couldn’t Load Models", bundle: .appLanguage)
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
            configuration.buttonProperties.primaryAction = UIAction { [weak self] _ in self?.loadModels() }
            contentUnavailableConfiguration = configuration
        }
        tableView.reloadData()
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
        content.text = preference.name(for: model)
        content.secondaryText = secondaryText(for: model)
        content.secondaryTextProperties.numberOfLines = 0
        cell.contentConfiguration = content
        cell.showsSelection(model.id == selectedID)
        return cell
    }

    private func secondaryText(for model: Model) -> String {
        guard let prices = priceSummary(for: model) else { return model.provider }
        return "\(model.provider)\n\(prices)"
    }

    /// "$0.30 input · $2.50 output per 1M tokens", omitting an unpriced side.
    private func priceSummary(for model: Model) -> String? {
        var parts: [String] = []
        if let input = model.inputPricePerMillion {
            parts.append(String(localized: "\(formatPrice(input)) input", bundle: .appLanguage))
        }
        if let output = model.outputPricePerMillion {
            parts.append(String(localized: "\(formatPrice(output)) output", bundle: .appLanguage))
        }
        guard !parts.isEmpty else { return nil }
        let prices = parts.joined(separator: " · ")
        return String(localized: "\(prices) per 1M tokens", bundle: .appLanguage)
    }

    private func formatPrice(_ usd: Double) -> String {
        usd.formatted(.currency(code: "USD").locale(AppLanguage.current.locale).precision(.fractionLength(2...4)))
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
        selectedID = model.id
        onSelect(model)
        tableView.deselectRow(at: indexPath, animated: true)
        renderCatalog()
        UIAccessibility.post(notification: .announcement, argument: String(localized: "Model \(preference.name(for: model))", bundle: .appLanguage))
    }
}
