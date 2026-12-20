import TranslatorCore
import UIKit

extension TranslationViewController {
    /// Keep the reader on the same caption when switching interface languages.
    func restoreReadingPosition(from previous: TranslationViewController) {
        revealedOriginals = previous.revealedOriginals
        captionScrollMode = previous.captionScrollMode
        if captionScrollMode == .manual, let row = previous.tableView.indexPathsForVisibleRows?.first {
            initialCaption = previous.dataSource.itemIdentifier(for: row)
        }
    }

    func bindViewModel() {
        viewModel.onPhrasesChanged = { [weak self] changes in self?.apply(changes) }
        viewModel.onStatusChanged = { [weak self] status in self?.render(status: status) }
        viewModel.onLevelChanged = { [weak self] level in self?.levelMeter.set(level: level) }
        viewModel.onNoticeChanged = { [weak self] notice in self?.render(notice: notice) }
        viewModel.onSpeakingChanged = { [weak self] _ in self?.renderConnectionStatus() }
        viewModel.onSpokenWordChanged = { [weak self] id, range in
            guard let self else { return }
            refreshPictureInPicture()
            if isFaceToFaceShown { faceToFaceView.showSpokenWord(range, for: id) }
            guard let indexPath = dataSource.indexPath(for: id) else { return }
            let cell = tableView.cellForRow(at: indexPath)
            (cell as? PhraseCell)?.showSpokenWord(range)
            (cell as? ReadingCell)?.showSpokenWord(range)
        }
        viewModel.onSpeaksTranslationsChanged = { [weak self] enabled in
            guard let self else { return }
            if !enabled, captionScrollMode == .spoken {
                updateFollowing(tableView)
            }
            renderSpeechToggle()
        }
        viewModel.onSpeechQueueChanged = { [weak self] in self?.renderJumpButton() }
        viewModel.onLanguagesChanged = { [weak self] in self?.renderLanguages() }
        viewModel.onModeChanged = { [weak self] _ in
            self?.renderMode()
            self?.renderListeningButtons()
        }
        viewModel.onModeLockChanged = { [weak self] in self?.renderListeningButtons() }
        viewModel.onFileChanged = { [weak self] in self?.renderTitle() }
        viewModel.onTranslationCompleted = { [weak self] phrase in
            // With speech on, the phone reads it out already.
            guard UIAccessibility.isVoiceOverRunning, self?.viewModel.speaksTranslations == false,
                  let translation = phrase.distinctTranslation else { return }
            // Queued, so a new caption never cuts off the one being read.
            let announcement = NSAttributedString(string: translation, attributes: [
                .accessibilitySpeechQueueAnnouncement: true,
                .accessibilitySpeechLanguage: phrase.targetLanguage.rawValue,
            ])
            UIAccessibility.post(notification: .announcement, argument: announcement)
        }

        // Show whatever happened before the view loaded, such as a notice from
        // starting at launch.
        render(status: viewModel.status)
        render(notice: viewModel.notice)
        renderSpeechToggle()
        apply(TranslationViewModel.PhraseChanges(inserted: viewModel.phrases.map(\.id)))
    }

    func apply(_ changes: TranslationViewModel.PhraseChanges) {
        refreshPictureInPicture()
        refreshLiveCaptions()
        if isFaceToFaceShown { faceToFaceView.apply(changes) }
        var snapshot = dataSource.snapshot()
        let structureChanged = !changes.inserted.isEmpty || !changes.removed.isEmpty
        if structureChanged || snapshot.numberOfSections == 0 {
            snapshot = NSDiffableDataSourceSnapshot()
            snapshot.appendSections([0])
            snapshot.appendItems(viewModel.phrases.map(\.id))
        }
        let updated = changes.updated.filter { snapshot.indexOfItem($0) != nil }
        if !updated.isEmpty {
            snapshot.reconfigureItems(updated)
        }

        // Revisions arrive many times a second; animating each one makes the
        // list shimmer, so only insertions and removals animate.
        let animate = structureChanged && !UIAccessibility.isReduceMotionEnabled
        dataSource.apply(snapshot, animatingDifferences: animate) { [weak self] in
            guard let self else { return }
            if let initialCaption, let row = dataSource.indexPath(for: initialCaption) {
                tableView.scrollToRow(at: row, at: .top, animated: false)
            } else {
                scrollToFollowedCaption(animateLatest: animate)
            }
            self.initialCaption = nil
            updateEmptyState()
        }
    }
}
