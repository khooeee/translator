import UIKit

/// The saved conversations and speeches in Documents/Translator.
final class ConversationLibraryViewController: UITableViewController {
    private let library: ConversationLibrary
    private let onOpen: (ConversationLibrary.Entry) -> Void
    private let onRename: (URL, URL) -> Void
    private let onDelete: (URL) -> Void
    private var entries: [ConversationLibrary.Entry] = []
    private let emptyLabel = UILabel()
    private var emptyState: UIView?

    init(
        library: ConversationLibrary,
        onOpen: @escaping (ConversationLibrary.Entry) -> Void,
        onRename: @escaping (URL, URL) -> Void,
        onDelete: @escaping (URL) -> Void
    ) {
        self.library = library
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
        title = String(localized: "Open")
        navigationItem.largeTitleDisplayMode = .never
        tableView.backgroundColor = TranslationTheme.canvas
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "File")
        emptyLabel.text = String(localized: "Saved conversations and speeches will show up here.")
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
        let cell = tableView.dequeueReusableCell(withIdentifier: "File", for: indexPath)
        let entry = entries[indexPath.row]
        var content = UIListContentConfiguration.subtitleCell()
        content.text = entry.title
        content.secondaryText = subtitle(for: entry)
        content.textProperties.font = TranslationTheme.rounded(.preferredFont(forTextStyle: .body))
        content.textProperties.numberOfLines = 1
        content.textProperties.lineBreakMode = .byTruncatingTail
        content.secondaryTextProperties.color = TranslationTheme.secondaryText
        content.secondaryTextProperties.font = .preferredFont(forTextStyle: .footnote)
        content.secondaryTextProperties.numberOfLines = 1
        cell.contentConfiguration = content
        cell.accessibilityLabel = "\(entry.title), \(content.secondaryText ?? "")"
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        onOpen(entries[indexPath.row])
    }

    override func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        let entry = entries[indexPath.row]
        let rename = UIContextualAction(style: .normal, title: String(localized: "Rename")) { [weak self] _, _, done in
            self?.rename(entry)
            done(true)
        }
        rename.backgroundColor = TranslationTheme.accent
        let delete = UIContextualAction(style: .destructive, title: String(localized: "Delete")) { [weak self] _, _, done in
            self?.delete(entry)
            done(true)
        }
        let configuration = UISwipeActionsConfiguration(actions: [delete, rename])
        configuration.performsFirstActionWithFullSwipe = true
        return configuration
    }

    private func reload() {
        entries = library.entries(maxPhrases: TranslationViewModel.maxPhrases)
        if entries.isEmpty {
            tableView.backgroundView = emptyState
            tableView.separatorStyle = .none
        } else {
            tableView.backgroundView = nil
            tableView.separatorStyle = .singleLine
        }
        tableView.reloadData()
    }

    private func subtitle(for entry: ConversationLibrary.Entry) -> String {
        let when = entry.savedAt.formatted(date: .abbreviated, time: .shortened)
        let captions = entry.captionCount == 1
            ? String(localized: "1 caption")
            : String(localized: "\(entry.captionCount) captions")
        guard let mode = entry.mode else { return "\(when) · \(captions)" }
        let name = switch mode {
        case .conversation: String(localized: "Conversation")
        case .speech: String(localized: "Speech")
        }
        return "\(when) · \(name) · \(captions)"
    }

    private func rename(_ entry: ConversationLibrary.Entry) {
        let prompt = SavePromptViewController(.fileName(
            title: String(localized: "Rename"),
            actionTitle: String(localized: "Rename"),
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
            showAlert(String(localized: "Name Already Taken"), message: String(localized: "Another file already uses that name."))
        } catch {
            showAlert(String(localized: "Couldn’t Rename"), message: String(localized: "The file is still in the library."))
        }
    }

    private func delete(_ entry: ConversationLibrary.Entry) {
        do {
            try library.delete(entry.url)
            onDelete(entry.url)
            reload()
        } catch {
            showAlert(String(localized: "Couldn’t Delete"), message: String(localized: "The file is still in the library."))
        }
    }

    private func showAlert(_ title: String, message: String) {
        present(UIAlertController.notice(title, message: message), animated: true)
    }
}
