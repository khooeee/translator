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

    /// Tapping the Listening status toggles following whatever is spoken next.
    func toggleFollowSpokenCaptionFromStatus() {
        guard viewModel.status == .listening else { return }
        setFollowingSpokenCaption(captionScrollMode != .spoken)
    }

    /// Lets the Listening status toggle following, and floats the pill at the top of
    /// the captions, clear of the jump button below. The pill shows for as long as
    /// captions follow speech, however following started.
    func configureFollowSpokenCaption() {
        statusView.onTap = { [weak self] in self?.toggleFollowSpokenCaptionFromStatus() }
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
