import UIKit

/// The saved conversations and speeches in Documents/Translator.
final class ConversationLibraryViewController: UITableViewController {
    private let library: ConversationLibrary
    private let sortPreference: ConversationSortPreference
    private let onOpen: (ConversationLibrary.Entry) -> Void
    private let onRename: (URL, URL) -> Void
    private let onDelete: (URL) -> Void
    private var entries: [ConversationLibrary.Entry] = []
    private var sort: ConversationSort
    private var expandedTitles = Set<URL>()
    private let emptyLabel = UILabel()
    private var emptyState: UIView?

    init(
        library: ConversationLibrary,
        sortPreference: ConversationSortPreference = ConversationSortPreference(),
        onOpen: @escaping (ConversationLibrary.Entry) -> Void,
        onRename: @escaping (URL, URL) -> Void,
        onDelete: @escaping (URL) -> Void
    ) {
        self.library = library
        self.sortPreference = sortPreference
        self.sort = sortPreference.sort
        self.onOpen = onOpen
        self.onRename = onRename
        self.onDelete = onDelete
        super.init(style: .insetGrouped)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = String(localized: "Open", bundle: .appLanguage)
        navigationItem.largeTitleDisplayMode = .never
        // Deferred so the checkmarks reflect the current sort each time it opens.
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            image: UIImage(systemName: "arrow.up.arrow.down"),
            menu: UIMenu(children: [
                UIDeferredMenuElement.uncached { [weak self] completion in
                    completion(self?.sortMenu().children ?? [])
                },
            ])
        )
        tableView.backgroundColor = TranslationTheme.canvas
        tableView.register(ConversationLibraryCell.self, forCellReuseIdentifier: ConversationLibraryCell.reuseIdentifier)
        emptyLabel.text = String(localized: "Saved conversations and speeches will show up here.", bundle: .appLanguage)
        emptyLabel.textColor = TranslationTheme.secondaryText
        emptyLabel.font = TranslationTheme.rounded(.preferredFont(forTextStyle: .body))
        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 0
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        let empty = UIView()
        empty.addSubview(emptyLabel)
        NSLayoutConstraint.activate([
            emptyLabel.leadingAnchor.constraint(equalTo: empty.leadingAnchor, constant: 32),
            emptyLabel.trailingAnchor.constraint(equalTo: empty.trailingAnchor, constant: -32),
            emptyLabel.centerYAnchor.constraint(equalTo: empty.centerYAnchor),
        ])
        emptyState = empty
        reload()
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        entries.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(
            withIdentifier: ConversationLibraryCell.reuseIdentifier, for: indexPath
        ) as! ConversationLibraryCell
        let entry = entries[indexPath.row]
        cell.configure(
            title: entry.title, subtitle: subtitle(for: entry),
            hasSummary: entry.hasSummary, expanded: expandedTitles.contains(entry.url)
        ) { [weak self] in
            self?.toggleTitle(for: entry.url)
        }
        return cell
    }

    private func toggleTitle(for url: URL) {
        guard let row = entries.firstIndex(where: { $0.url == url }) else { return }
        expandedTitles.formSymmetricDifference([url])
        tableView.reconfigureRows(at: [IndexPath(row: row, section: 0)])
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        onOpen(entries[indexPath.row])
    }

    override func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        let entry = entries[indexPath.row]
        let rename = UIContextualAction(style: .normal, title: String(localized: "Rename", bundle: .appLanguage)) { [weak self] _, _, done in
            self?.rename(entry)
            done(true)
        }
        rename.backgroundColor = TranslationTheme.accent
        let delete = UIContextualAction(style: .destructive, title: String(localized: "Delete", bundle: .appLanguage)) { [weak self] _, _, done in
            self?.delete(entry)
            done(true)
        }
        let configuration = UISwipeActionsConfiguration(actions: [delete, rename])
        configuration.performsFirstActionWithFullSwipe = true
        return configuration
    }

    private func reload() {
        entries = library.entries(maxPhrases: TranslationViewModel.maxPhrases, sort: sort)
        expandedTitles.formIntersection(entries.map(\.url))
        if entries.isEmpty {
            tableView.backgroundView = emptyState
            tableView.separatorStyle = .none
        } else {
            tableView.backgroundView = nil
            tableView.separatorStyle = .singleLine
        }
        tableView.reloadData()
    }

    private func sortMenu() -> UIMenu {
        func action(for sort: ConversationSort) -> UIAction {
            UIAction(title: sort.title, state: sort == self.sort ? .on : .off) { [weak self] _ in
                self?.selectSort(sort)
            }
        }
        let groups = ConversationSort.Group.allCases.map { group in
            UIMenu(title: group.title, options: .displayInline, children: group.options.map(action(for:)))
        }
        return UIMenu(title: String(localized: "Sort", bundle: .appLanguage), children: groups)
    }

    private func selectSort(_ sort: ConversationSort) {
        self.sort = sort
        sortPreference.select(sort)
        reload()
    }

    private func subtitle(for entry: ConversationLibrary.Entry) -> String {
        let when = entry.savedAt.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened, locale: AppLanguage.current.locale))
        let captions = String(localized: "\(entry.captionCount) captions", bundle: .appLanguage, locale: AppLanguage.current.locale)
        guard let mode = entry.mode else { return "\(when) · \(captions)" }
        return "\(when) · \(mode.displayName) · \(captions)"
    }

    private func rename(_ entry: ConversationLibrary.Entry) {
        let prompt = SavePromptViewController(.fileName(
            title: String(localized: "Rename", bundle: .appLanguage),
            actionTitle: String(localized: "Rename", bundle: .appLanguage),
            suggestion: entry.url.deletingPathExtension().lastPathComponent,
            save: { [weak self] name in self?.applyRename(entry, to: name) }
        ))
        present(prompt, animated: true)
    }

    private func applyRename(_ entry: ConversationLibrary.Entry, to name: String) {
        do {
            let renamed = try library.rename(entry.url, to: name, maxPhrases: TranslationViewModel.maxPhrases)
            onRename(entry.url, renamed.url)
            reload()
        } catch ConversationLibrary.WriteError.nameTaken {
            showAlert(String(localized: "Name Already Taken", bundle: .appLanguage), message: String(localized: "Another file already uses that name.", bundle: .appLanguage))
        } catch {
            showAlert(String(localized: "Couldn’t Rename", bundle: .appLanguage), message: String(localized: "The file is still in the library.", bundle: .appLanguage))
        }
    }

    private func delete(_ entry: ConversationLibrary.Entry) {
        do {
            try library.delete(entry.url)
            onDelete(entry.url)
            reload()
        } catch {
            showAlert(String(localized: "Couldn’t Delete", bundle: .appLanguage), message: String(localized: "The file is still in the library.", bundle: .appLanguage))
        }
    }

    private func showAlert(_ title: String, message: String) {
        present(UIAlertController.notice(title, message: message), animated: true)
    }
}
