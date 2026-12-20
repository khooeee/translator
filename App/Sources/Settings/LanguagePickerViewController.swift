import TranslatorCore
import UIKit

final class LanguagePickerViewController: UITableViewController, UISearchResultsUpdating {
    enum Mode {
        case source
        case target
        case app

        var title: String {
            switch self {
            case .app: String(localized: "App Language", bundle: .appLanguage)
            case .source: String(localized: "From", bundle: .appLanguage)
            case .target: String(localized: "To", bundle: .appLanguage)
            }
        }
    }

    static var autoDetectTitle: String { String(localized: "Auto Detect", bundle: .appLanguage) }

    private struct Option {
        /// Nil represents Auto Detect or System Default.
        let language: TranslationLanguage?
        /// In the reader's language, e.g. "Japanese".
        let name: String
        /// In the language itself, e.g. "日本語".
        let nativeName: String?
    }

    private let mode: Mode
    private let options: [Option]
    private var visibleOptions: [Option]
    private let current: TranslationLanguage?
    private let onSelect: (TranslationLanguage?) -> Void
    private let search = UISearchController(searchResultsController: nil)
    private var showsSearch: Bool { mode != .app }

    init(mode: Mode, current: TranslationLanguage?, onSelect: @escaping (TranslationLanguage?) -> Void) {
        self.mode = mode
        self.current = current
        self.onSelect = onSelect
        let languages = TranslationLanguage.allCases
            .map { language -> Option in
                // App Language selects a writing system. From and To select spoken languages.
                switch (mode, language) {
                case (.app, .chinese):
                    Option(language: language, name: String(localized: "Chinese (Simplified)", bundle: .appLanguage), nativeName: "简体中文")
                case (.app, .cantonese):
                    Option(language: language, name: String(localized: "Chinese (Traditional)", bundle: .appLanguage), nativeName: "繁體中文")
                default:
                    Option(
                        language: language,
                        name: language.displayName,
                        nativeName: language.name(in: Locale(identifier: language.rawValue))
                    )
                }
            }
            .sorted { $0.name.compare($1.name, locale: AppLanguage.current.locale) == .orderedAscending }
        let automatic: String? = switch mode {
        case .source: Self.autoDetectTitle
        case .target: nil
        case .app: String(localized: "System Default", bundle: .appLanguage)
        }
        if let automatic {
            options = [Option(language: nil, name: automatic, nativeName: nil)] + languages
        } else {
            options = languages
        }
        visibleOptions = options
        super.init(style: .insetGrouped)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = mode.title
        navigationItem.largeTitleDisplayMode = .never
        tableView.backgroundColor = TranslationTheme.canvas
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "Language")
        if showsSearch {
            search.searchBar.placeholder = String(localized: "Search languages", bundle: .appLanguage)
            search.searchResultsUpdater = self
            search.obscuresBackgroundDuringPresentation = false
            search.hidesNavigationBarDuringPresentation = false
            definesPresentationContext = true
            navigationItem.searchController = search
            navigationItem.hidesSearchBarWhenScrolling = false
            tableView.keyboardDismissMode = .onDrag
        }
    }

    func updateSearchResults(for searchController: UISearchController) {
        renderOptions()
    }

    private func renderOptions() {
        let query = search.searchBar.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if query.isEmpty {
            visibleOptions = options
        } else {
            visibleOptions = options.filter { option in
                option.name.localizedStandardContains(query)
                    || option.nativeName?.localizedStandardContains(query) == true
            }
        }
        contentUnavailableConfiguration = visibleOptions.isEmpty ? UIContentUnavailableConfiguration.search() : nil
        tableView.reloadData()
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        visibleOptions.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "Language", for: indexPath)
        let option = visibleOptions[indexPath.row]
        var content = UIListContentConfiguration.subtitleCell()
        content.text = option.name
        if let language = option.language, let nativeName = option.nativeName, nativeName != option.name {
            // VoiceOver reads the native name in its own language.
            content.secondaryAttributedText = NSAttributedString(
                string: nativeName,
                attributes: [
                    .accessibilitySpeechLanguage: language.rawValue,
                    .font: UIFont.preferredFont(forTextStyle: .subheadline),
                    .foregroundColor: UIColor.secondaryLabel,
                ]
            )
        }
        cell.contentConfiguration = content
        cell.showsSelection(current == option.language)
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let selected = visibleOptions[indexPath.row].language
        if showsSearch { search.searchBar.resignFirstResponder() }
        // A new interface language replaces the whole navigation stack.
        if mode != .app || selected == current {
            navigationController?.popViewController(animated: true)
        }
        if selected != current { onSelect(selected) }
    }
}
