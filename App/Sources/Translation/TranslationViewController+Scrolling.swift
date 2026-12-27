import TranslatorCore
import UIKit

extension TranslationViewController {
    /// Tapping a listening caption can turn on follow before playback starts.
    func toggleFollowSpokenCaption(for id: PhraseID) {
        guard viewModel.speaksTranslations else { return }
        let isListening = viewModel.phrase(for: id)?.sourceState == .provisional
        guard viewModel.speaking == id || isListening else { return }
        if captionScrollMode == .spoken {
            updateFollowing(tableView)
        } else {
            captionScrollMode = .spoken
            scrollToFollowedCaption(animateLatest: false)
        }
    }

    /// Floats the pill at the top of the captions for as long as follow mode is active.
    func configureFollowSpokenCaption() {
        followPill.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(followPill)
        let readable = view.readableContentGuide
        NSLayoutConstraint.activate([
            followPill.topAnchor.constraint(equalTo: tableView.topAnchor, constant: 12),
            followPill.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            followPill.leadingAnchor.constraint(greaterThanOrEqualTo: readable.leadingAnchor),
            followPill.trailingAnchor.constraint(lessThanOrEqualTo: readable.trailingAnchor),
        ])
    }

    func scrollToFollowedCaption(animateLatest: Bool) {
        switch captionScrollMode {
        case .latest:
            tableView.scrollToLatestRow(animated: animateLatest)
        case .spoken:
            scrollToActiveCaption()
        case .manual:
            break
        }
    }

    private func scrollToActiveCaption() {
        let speaking = viewModel.speaking
        let id = speaking ?? viewModel.phrases.last(where: { $0.sourceState == .provisional })?.id
        guard let id, let indexPath = dataSource.indexPath(for: id) else { return }
        let visible = tableView.bounds.inset(by: tableView.adjustedContentInset)
        let caption = tableView.rectForRow(at: indexPath)
        let height = min(caption.height, visible.height)
        // Keep the latest words of a long listening caption in view.
        let top = speaking == nil ? caption.maxY - height : caption.minY
        let isAbove = top < visible.minY - 1
        guard isAbove || top + height > visible.maxY + 1 else { return }
        let position: UITableView.ScrollPosition
        if caption.height > visible.height {
            position = speaking == nil ? .bottom : .top
        } else {
            position = isAbove ? .top : .bottom
        }
        tableView.scrollToRow(at: indexPath, at: position, animated: false)
    }
}
