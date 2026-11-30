import UIKit
import UniformTypeIdentifiers

/// The saved conversations and speeches in Documents/Translator.
final class ConversationLibraryViewController: UITableViewController, UIDocumentPickerDelegate {
    private let library: ConversationLibrary
    private let onOpen: (ConversationLibrary.Entry) -> Void
    private let onDelete: (URL) -> Void
    private var entries: [ConversationLibrary.Entry] = []
    private let emptyLabel = UILabel()
    private var emptyState: UIView?

    init(library: ConversationLibrary, onOpen: @escaping (ConversationLibrary.Entry) -> Void, onDelete: @escaping (URL) -> Void) {
        self.library = library
        self.onOpen = onOpen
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
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: String(localized: "Import"),
            primaryAction: UIAction { [weak self] _ in self?.importFile() }
        )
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
        let share = UIContextualAction(style: .normal, title: String(localized: "Share")) { [weak self] _, _, done in
            self?.share(entry, from: indexPath)
            done(true)
        }
        share.backgroundColor = TranslationTheme.primary
        let delete = UIContextualAction(style: .destructive, title: String(localized: "Delete")) { [weak self] _, _, done in
            self?.delete(entry)
            done(true)
        }
        let configuration = UISwipeActionsConfiguration(actions: [delete, share])
        configuration.performsFirstActionWithFullSwipe = true
        return configuration
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let file = urls.first else { return }
        do {
            _ = try library.importFile(at: file, maxPhrases: TranslationViewModel.maxPhrases)
            try? FileManager.default.removeItem(at: file)
            reload()
        } catch ConversationArchive.FileError.unsupportedVersion {
            showAlert(String(localized: "Couldn’t Import"), message: String(localized: "This version of the file isn’t supported."))
        } catch {
            showAlert(String(localized: "Couldn’t Import"), message: String(localized: "Choose a valid file saved by Translator."))
        }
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

    private func importFile() {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.json], asCopy: true)
        picker.delegate = self
        present(picker, animated: true)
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

    private func share(_ entry: ConversationLibrary.Entry, from indexPath: IndexPath) {
        let activity = UIActivityViewController(activityItems: [entry.url], applicationActivities: nil)
        if let popover = activity.popoverPresentationController {
            popover.sourceView = tableView
            popover.sourceRect = tableView.rectForRow(at: indexPath)
        }
        present(activity, animated: true)
    }

    private func showAlert(_ title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: String(localized: "OK"), style: .default))
        present(alert, animated: true)
    }
}
