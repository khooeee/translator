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

    /// Tapping the caption being spoken toggles following it, acknowledged by a toast.
    func toggleFollowSpokenCaption(for id: PhraseID) {
        guard viewModel.speaksTranslations, viewModel.speaking == id else { return }
        let following = captionScrollMode != .spoken
        setFollowingSpokenCaption(following)
        followToast.show(following
            ? String(localized: "Following spoken caption")
            : String(localized: "Stopped following spoken caption"))
    }

    /// Floats the toast at the top of the captions, clear of the jump button below.
    func configureFollowToast() {
        followToast.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(followToast)
        let readable = view.readableContentGuide
        NSLayoutConstraint.activate([
            followToast.topAnchor.constraint(equalTo: tableView.topAnchor, constant: 12),
            followToast.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            followToast.leadingAnchor.constraint(greaterThanOrEqualTo: readable.leadingAnchor),
            followToast.trailingAnchor.constraint(lessThanOrEqualTo: readable.trailingAnchor),
        ])
    }
}
