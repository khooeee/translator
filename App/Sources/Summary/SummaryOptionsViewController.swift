import TranslatorCore
import UIKit

final class SummaryOptionsViewController: UITableViewController {
    private enum Row {
        case output(TranscriptSummary.Output)
        case language, model, effort, previous
    }

    private var sections: [[Row]] {
        var rows: [[Row]] = [TranscriptSummary.Output.allCases.map(Row.output), [.language, .model]]
        if settings.options.effort != nil { rows[1].append(.effort) }
        if viewModel.summary != nil && matchingSummary == nil { rows.append([.previous]) }
        return rows
    }

    private let client: InworldClient
    private let transcript: String
    private let viewModel: TranslationViewModel
    private var settings: SummarySettings
    private var models: [InworldClient.Model] = []
    private var loadError: String?
    private var loadTask: Task<Void, Never>?
    private let summarizeButton = UIButton(configuration: .filled())

    /// When Summarize already opens this summary, a separate link would be redundant.
    private var matchingSummary: TranscriptSummary? {
        guard settings.model != nil, let summary = viewModel.summary, summary.options == settings.options else { return nil }
        return summary
    }

    init(client: InworldClient, transcript: String, viewModel: TranslationViewModel) {
        self.client = client
        self.transcript = transcript
        self.viewModel = viewModel
        settings = SummarySettings(defaults: viewModel.defaults, language: viewModel.targetLanguage)
        super.init(style: .insetGrouped)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    deinit { loadTask?.cancel() }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = String(localized: "Summarize", bundle: .appLanguage)
        tableView.backgroundColor = TranslationTheme.canvas
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "Option")
        TranslationTheme.configurePrimaryButton(summarizeButton) {
            $0.title = String(localized: "Summarize", bundle: .appLanguage)
        }
        summarizeButton.addAction(UIAction { [weak self] _ in self?.start() }, for: .primaryActionTriggered)
        let footer = UIView()
        footer.addSubview(summarizeButton)
        tableView.tableFooterView = footer
        loadModels()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard let footer = tableView.tableFooterView else { return }
        let frame = tableView.readableContentGuide.layoutFrame
        let height = max(52, summarizeButton.intrinsicContentSize.height)
        summarizeButton.frame = CGRect(x: frame.minX, y: 0, width: frame.width, height: height)
        if footer.frame.height != height + 20 {
            footer.frame.size.height = height + 20
            tableView.tableFooterView = footer
        }
    }

    private func loadModels() {
        loadError = nil
        summarizeButton.isEnabled = false
        tableView.reloadData()
        loadTask = Task { [weak self, client] in
            do {
                let models = try await client.listModels()
                guard let self, !Task.isCancelled else { return }
                self.models = models
                if let current = models.first(where: { $0.id == settings.options.modelID }) {
                    settings.select(current)
                } else if models.isEmpty {
                    loadError = String(localized: "No chat models are available for this API key.", bundle: .appLanguage)
                }
            } catch {
                self?.loadError = SummaryViewController.message(for: error)
            }
            self?.refresh()
        }
    }

    private func refresh() {
        summarizeButton.isEnabled = settings.model != nil
        tableView.reloadData()
    }

    override func numberOfSections(in tableView: UITableView) -> Int {
        sections.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        sections[section].count
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        section == 0 ? String(localized: "Output", bundle: .appLanguage) : nil
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        guard section == 1 else { return nil }
        if let loadError { return loadError }
        if !models.isEmpty && settings.model == nil {
            return String(localized: "The previous model isn’t available. Choose a model to continue.", bundle: .appLanguage)
        }
        return nil
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "Option", for: indexPath)
        var content = UIListContentConfiguration.valueCell()
        cell.showsSelection(false)
        cell.accessoryType = .disclosureIndicator
        cell.selectionStyle = .default
        switch sections[indexPath.section][indexPath.row] {
        case .output(let output):
            content = .subtitleCell()
            content.textToSecondaryTextVerticalPadding += 3
            content.text = output.title
            content.secondaryText = output.subtitle
            cell.showsSelection(settings.options.output == output)
        case .language:
            content.text = String(localized: "Language", bundle: .appLanguage)
            content.secondaryText = settings.options.language.displayName
        case .model:
            content.text = String(localized: "Model", bundle: .appLanguage)
            if let model = settings.model {
                content.secondaryText = settings.preference.name(for: model)
            } else if loadError != nil {
                content.secondaryText = String(localized: "Try Again", bundle: .appLanguage)
            } else if models.isEmpty {
                content.secondaryText = String(localized: "Loading…", bundle: .appLanguage)
                cell.accessoryType = .none
                cell.selectionStyle = .none
            } else {
                content.secondaryText = String(localized: "Choose Model", bundle: .appLanguage)
            }
        case .effort:
            content.text = String(localized: "Effort", bundle: .appLanguage)
            content.secondaryText = settings.options.effort?.title
        case .previous:
            content.text = String(localized: "View Last Summary", bundle: .appLanguage)
            content.secondaryText = viewModel.summary?.options.language.displayName
        }
        content.secondaryTextProperties.numberOfLines = 0
        cell.contentConfiguration = content
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        switch sections[indexPath.section][indexPath.row] {
        case .output(let output):
            settings.options.output = output
            refresh()
        case .language: pickLanguage()
        case .model: pickModel()
        case .effort: pickEffort(at: indexPath)
        case .previous:
            if let summary = viewModel.summary {
                SummaryViewController(summary: summary).presentSheet(from: self)
            }
        }
    }

    private func pickLanguage() {
        let picker = LanguagePickerViewController(mode: .target, current: settings.options.language) { [weak self] language in
            guard let language else { return }
            self?.settings.options.language = language
            self?.refresh()
        }
        navigationController?.pushViewController(picker, animated: true)
    }

    private func pickModel() {
        if loadError != nil { return loadModels() }
        guard !models.isEmpty else { return }
        let picker = ModelPickerViewController(
            preference: settings.preference,
            selectedID: settings.options.modelID,
            catalog: { [models] in models }
        ) { [weak self] model in
            self?.settings.select(model)
            self?.refresh()
            self?.navigationController?.popViewController(animated: true)
        }
        navigationController?.pushViewController(picker, animated: true)
    }

    private func pickEffort(at indexPath: IndexPath) {
        guard let model = settings.model else { return }
        let sheet = UIAlertController(title: String(localized: "Effort", bundle: .appLanguage), message: nil, preferredStyle: .actionSheet)
        for level in model.reasoningEfforts {
            let title = level == settings.options.effort ? "✓ \(level.title)" : level.title
            let action = UIAlertAction(title: title, style: .default) { [weak self] _ in
                self?.settings.options.effort = level
                self?.refresh()
            }
            sheet.addAction(action)
        }
        sheet.addAction(UIAlertAction(title: String(localized: "Cancel", bundle: .appLanguage), style: .cancel))
        sheet.popoverPresentationController?.sourceView = tableView.cellForRow(at: indexPath)
        present(sheet, animated: true)
    }

    private func start() {
        guard settings.model != nil else { return }
        settings.remember()
        let result = SummaryViewController(
            client: client, transcript: transcript, options: settings.options, cached: matchingSummary
        ) { [weak self] summary in
            self?.viewModel.storeSummary(summary)
            self?.refresh()
        }
        result.presentSheet(from: self)
    }
}
