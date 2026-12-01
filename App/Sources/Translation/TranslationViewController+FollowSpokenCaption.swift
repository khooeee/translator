import TranslatorCore
import UIKit

extension TranslationViewController {
    func setFollowingSpokenCaption(_ enabled: Bool) {
        guard viewModel.speaksTranslations else { return }
        if enabled {
            guard captionScrollMode != .spoken else { return }
            captionScrollMode = .spoken
            scrollToFollowedCaption(animateLatest: false)
        } else if captionScrollMode == .spoken {
            updateFollowing(tableView)
        }
    }

    /// Tapping the caption being spoken toggles following it.
    func toggleFollowSpokenCaption(for id: PhraseID) {
        guard viewModel.speaksTranslations, viewModel.speaking == id else { return }
        setFollowingSpokenCaption(captionScrollMode != .spoken)
    }

    /// The caption's Listening label can turn on follow before speech begins.
    func toggleFollowSpokenCaptionFromLabel(for id: PhraseID) {
        guard viewModel.speaking == id || viewModel.phrase(for: id)?.sourceState == .provisional else { return }
        setFollowingSpokenCaption(captionScrollMode != .spoken)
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
