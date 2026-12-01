import TranslatorCore
import UIKit

extension TranslationViewController {
    /// The listening paragraph in Speech mode can turn on follow before playback starts.
    func toggleFollowSpokenCaption(for id: PhraseID) {
        guard viewModel.speaksTranslations else { return }
        let isListeningParagraph = viewModel.mode == .speech && viewModel.phrase(for: id)?.sourceState == .provisional
        guard viewModel.speaking == id || isListeningParagraph else { return }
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
}
