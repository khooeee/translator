import UIKit

/// Captions floating over other apps.
extension TranslationViewController {
    /// Redraws the floating captions while they are shown or may start.
    func refreshPictureInPicture() {
        if let pictureInPicture, pictureInPicture.needsCaptionUpdates { updatePictureInPicture(pictureInPicture) }
    }

    func updatePictureInPicture(_ pictureInPicture: CaptionPictureInPicture) {
        pictureInPicture.update(phrases: viewModel.phrases, speaking: viewModel.speaking, spokenWord: viewModel.spokenWord,
                                emptyText: viewModel.status.displayName)
    }

    /// Show the video inline during the system's transition to the floating window.
    func updatePictureInPictureSource() {
        guard let pictureInPicture else { return }
        if pictureInPicture.showsPreview {
            view.insertSubview(pictureInPicture.sourceView, aboveSubview: isFaceToFaceShown ? faceToFaceView : tableView)
        } else {
            view.insertSubview(pictureInPicture.sourceView, belowSubview: tableView)
        }
    }
}
