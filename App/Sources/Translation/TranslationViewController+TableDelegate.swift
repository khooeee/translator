import TranslatorCore
import UIKit

// MARK: - UITableViewDelegate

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
        let distanceFromBottom = scrollView.contentSize.height - scrollView.contentOffset.y - scrollView.bounds.height + scrollView.adjustedContentInset.bottom
        captionScrollMode = distanceFromBottom < 40 ? .latest : .manual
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
