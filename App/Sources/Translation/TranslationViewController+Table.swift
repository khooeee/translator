import TranslatorCore
import UIKit

/// The captions list: its rows, scrolling and long-press menu.
extension TranslationViewController {
    func configureTable() {
        tableView.register(PhraseCell.self, forCellReuseIdentifier: PhraseCell.reuseIdentifier)
        tableView.register(ReadingCell.self, forCellReuseIdentifier: ReadingCell.reuseIdentifier)
        tableView.delegate = self
        tableView.allowsSelection = false
        tableView.backgroundColor = TranslationTheme.canvas
        tableView.separatorStyle = .none
        tableView.contentInset = UIEdgeInsets(top: 8, left: 0, bottom: 8, right: 0)
        tableView.keyboardDismissMode = .onDrag
        tableView.translatesAutoresizingMaskIntoConstraints = false

        dataSource = CaptionDataSource(tableView: tableView) { [weak self] tableView, indexPath, id in
            let phrase = self?.viewModel.phrase(for: id)
            let isSpeaking = self?.viewModel.speaking == id
            let spokenWord = isSpeaking ? self?.viewModel.spokenWord : nil
            // A talk reads as paragraphs; a conversation as speech bubbles.
            if self?.viewModel.mode == .speech {
                let cell = tableView.dequeueReusableCell(withIdentifier: ReadingCell.reuseIdentifier, for: indexPath) as! ReadingCell
                if let phrase {
                    cell.configure(with: phrase, isSpeaking: isSpeaking, spokenWord: spokenWord,
                                   showsOriginal: self?.revealedOriginals.contains(id) == true)
                }
                cell.onCopy = { [weak self] text in self?.copy(text) }
                cell.onToggleOriginal = { [weak self] in self?.toggleOriginal(id) }
                cell.onTapActiveParagraph = { [weak self] in self?.toggleFollowSpokenCaption(for: id) }
                return cell
            }
            let cell = tableView.dequeueReusableCell(withIdentifier: PhraseCell.reuseIdentifier, for: indexPath) as! PhraseCell
            if let phrase {
                cell.configure(with: phrase, isSpeaking: isSpeaking, spokenWord: spokenWord)
            }
            cell.onCopy = { [weak self] text in self?.copy(text) }
            cell.onTapActiveBubble = { [weak self] in self?.toggleFollowSpokenCaption(for: id) }
            return cell
        }
        dataSource.defaultRowAnimation = .fade
    }
}

extension TranslationViewController: UITableViewDelegate {
    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        captionScrollMode = .manual
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        guard captionScrollMode == .manual else { return }
        updateFollowing(scrollView)
    }

    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if !decelerate { updateFollowing(scrollView) }
    }

    func scrollViewShouldScrollToTop(_ scrollView: UIScrollView) -> Bool {
        captionScrollMode = .manual
        return true
    }

    /// Back at the bottom means the user wants to follow along again.
    func updateFollowing(_ scrollView: UIScrollView) {
        captionScrollMode = scrollView.isNearBottom ? .latest : .manual
    }

    func tableView(_ tableView: UITableView, contextMenuConfigurationForRowAt indexPath: IndexPath, point: CGPoint) -> UIContextMenuConfiguration? {
        guard let id = dataSource.itemIdentifier(for: indexPath), let phrase = viewModel.phrase(for: id) else { return nil }
        let configuration = UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { [weak self] _ in
            let contents: [TranslationViewModel.TranscriptContent] = phrase.distinctTranslation == nil
                ? [.original]
                : TranslationViewModel.TranscriptContent.allCases
            return UIMenu(title: String(localized: "Copy", bundle: .appLanguage), children: contents.map { content in
                UIAction(title: content.copyTitle, image: UIImage(systemName: content.icon)) { _ in
                    self?.copy(content.text(for: phrase) ?? "")
                }
            })
        }
        configuration.preferredMenuElementOrder = .fixed
        return configuration
    }
}
