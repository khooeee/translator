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

    func toggleFollowSpokenCaption(for id: PhraseID, anchor: UIView) {
        guard viewModel.speaksTranslations, viewModel.speaking == id else { return }
        let following = captionScrollMode != .spoken
        setFollowingSpokenCaption(following)
        if following { showFollowingSpokenCaptionTooltip(below: anchor) }
    }

    func showFollowingSpokenCaptionTooltip(below anchor: UIView) {
        hideFollowingSpokenCaptionTooltip()
        let tooltip = FollowSpokenCaptionTooltip()
        view.addSubview(tooltip)
        view.layoutIfNeeded()
        tooltip.place(below: anchor, in: view)
        followingSpokenCaptionTooltip = tooltip
    }

    func hideFollowingSpokenCaptionTooltip() {
        followingSpokenCaptionTooltip?.removeFromSuperview()
        followingSpokenCaptionTooltip = nil
    }
}
