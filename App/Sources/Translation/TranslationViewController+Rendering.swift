import AVKit
import TranslatorCore
import UIKit

extension TranslationViewController {
    func render(status: SessionStatus) {
        renderConnectionStatus()
        renderLanguages()
        renderJumpButton()
        if let pictureInPicture {
            if status.isRunning {
                updatePictureInPicture(pictureInPicture)
            }
            pictureInPicture.setAutomaticStartEnabled(status.isRunning && status != .interrupted)
            if !status.isRunning {
                pictureInPicture.stop()
            }
        }
        renderPictureInPictureButton()
        renderListeningButtons()
        if !status.isRunning {
            levelMeter.reset()
        }
        // Captions are read at arm's length; don't let the screen lock mid-conversation.
        UIApplication.shared.isIdleTimerDisabled = status.isRunning

        switch status {
        case .listening, .reconnecting, .waitingForNetwork, .interrupted:
            UIAccessibility.post(notification: .announcement, argument: ConnectionStatusView.describe(status).0)
        default:
            break
        }
    }

    func renderConnectionStatus() {
        statusView.show(viewModel.status, speaking: viewModel.speaking != nil, compact: usesCompactLayout)
    }

    func render(notice: TranslationViewModel.Notice?) {
        if let notice {
            noticeView.show(notice)
            UIAccessibility.post(notification: .announcement, argument: notice.message)
        }
        UIView.animate(withDuration: UIAccessibility.isReduceMotionEnabled ? 0 : 0.2) {
            self.noticeView.isHidden = notice == nil
            self.view.layoutIfNeeded()
        }
    }

    func renderLanguages() {
        let canChange = viewModel.canChangeLanguages
        sourceButton.isEnabled = canChange
        targetButton.isEnabled = canChange
        let source = sourceLanguageName
        sourceButton.configuration?.title = String(localized: "From · \(source)")
        sourceButton.accessibilityValue = source
        let target = viewModel.targetLanguage.name()
        targetButton.configuration?.title = String(localized: "To · \(target)")
        targetButton.accessibilityValue = target
        compactLanguageButton.configuration?.title = String(localized: "\(source) → \(target)")
        compactLanguageButton.accessibilityValue = String(localized: "From \(source), to \(target)")
        renderTitle()
    }

    /// The open file's name, or the app's, with “Edited” beneath while the file
    /// has unsaved changes. In iPhone landscape the languages take its place.
    func renderTitle() {
        let name = viewModel.openFileTitle ?? String(localized: "Translator")
        let edited = viewModel.openFileURL != nil && viewModel.hasUnsavedChanges
        guard usesCompactLayout else {
            navigationItem.titleView = nil
            navigationItem.title = name
            setTitleSubtitle(edited ? String(localized: "Edited") : nil)
            return
        }
        setTitleSubtitle(nil)
        if viewModel.canChangeLanguages {
            navigationItem.title = name
            navigationItem.titleView = compactLanguageButton
        } else {
            let source = sourceLanguageName
            let target = viewModel.targetLanguage.name()
            navigationItem.titleView = nil
            navigationItem.title = viewModel.mode == .conversation
                ? String(localized: "\(source) ↔ \(target)")
                : String(localized: "\(source) → \(target)")
        }
    }

    private var sourceLanguageName: String {
        viewModel.sourceLanguage?.name() ?? LanguagePickerViewController.autoDetectTitle
    }

    private func setTitleSubtitle(_ subtitle: String?) {
        guard #available(iOS 26, *) else { return }
        navigationItem.subtitle = subtitle
    }

    /// Switches between speech bubbles and the reading view.
    func renderMode() {
        revealedOriginals.removeAll()
        dataSource.applySnapshotUsingReloadData(dataSource.snapshot()) { [weak self] in
            self?.scrollToFollowedCaption(animateLatest: false)
        }
    }

    func toggleOriginal(_ id: PhraseID) {
        if revealedOriginals.remove(id) == nil {
            revealedOriginals.insert(id)
        }
        var snapshot = dataSource.snapshot()
        guard snapshot.indexOfItem(id) != nil else { return }
        snapshot.reconfigureItems([id])
        dataSource.apply(snapshot, animatingDifferences: !UIAccessibility.isReduceMotionEnabled)
    }

    func renderJumpButton() {
        jumpButton.isHidden = !viewModel.canJumpToLatestSpeech
    }

    /// Redraws the floating captions while they are shown or may start.
    func refreshPictureInPicture() {
        if let pictureInPicture, pictureInPicture.needsCaptionUpdates { updatePictureInPicture(pictureInPicture) }
    }

    func updatePictureInPicture(_ pictureInPicture: CaptionPictureInPicture) {
        pictureInPicture.update(phrases: viewModel.phrases, speaking: viewModel.speaking, spokenWord: viewModel.spokenWord,
                                emptyText: ConnectionStatusView.describe(viewModel.status).0)
    }

    func renderPictureInPictureButton() {
        guard let pictureInPicture, let button = pictureInPictureButton else { return }
        if pictureInPicture.isEngaged {
            button.image = AVPictureInPictureController.pictureInPictureButtonStopImage
            button.accessibilityLabel = String(localized: "Stop Picture in Picture")
            button.isEnabled = true
        } else {
            button.image = AVPictureInPictureController.pictureInPictureButtonStartImage
            button.accessibilityLabel = String(localized: "Start Picture in Picture")
            let status = viewModel.status
            button.isEnabled = status.isRunning && status != .starting && status != .interrupted
        }
        // Show the video inline during the system's transition to the floating window.
        if pictureInPicture.showsPreview {
            view.insertSubview(pictureInPicture.sourceView, aboveSubview: tableView)
        } else {
            view.insertSubview(pictureInPicture.sourceView, belowSubview: tableView)
        }
    }

    func updateEmptyState() {
        tableView.backgroundView = viewModel.phrases.isEmpty ? emptyView : nil
    }

    func scrollToFollowedCaption(animateLatest: Bool) {
        switch captionScrollMode {
        case .latest:
            scrollToLatest(animated: animateLatest)
        case .spoken:
            scrollToActiveCaption()
        case .manual:
            break
        }
    }

    private func scrollToLatest(animated: Bool) {
        let rows = tableView.numberOfRows(inSection: 0)
        guard tableView.numberOfSections > 0, rows > 0 else { return }
        tableView.scrollToRow(at: IndexPath(row: rows - 1, section: 0), at: .bottom, animated: animated)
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

    func copy(_ text: String) {
        guard !text.isEmpty else { return }
        UIPasteboard.general.string = text
        UIAccessibility.post(notification: .announcement, argument: String(localized: "Copied"))
    }

    func showAlert(_ title: String, message: String) {
        let host = navigationController?.topViewController ?? self
        host.present(UIAlertController.notice(title, message: message), animated: true)
    }
}
