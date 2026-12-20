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
        refreshLiveCaptions()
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
        sourceButton.configuration?.title = String(localized: "From · \(source)", bundle: .appLanguage)
        sourceButton.accessibilityValue = source
        let target = viewModel.targetLanguage.displayName
        targetButton.configuration?.title = String(localized: "To · \(target)", bundle: .appLanguage)
        targetButton.accessibilityValue = target
        compactLanguageButton.configuration?.title = String(localized: "\(source) → \(target)", bundle: .appLanguage)
        compactLanguageButton.accessibilityValue = String(localized: "From \(source), to \(target)", bundle: .appLanguage)
        renderTitle()
        if isFaceToFaceShown { faceToFaceView.renderLanguages() }
    }

    /// The open file's name, or the app's, with “Edited” beneath while the file
    /// has unsaved changes. In iPhone landscape the languages take its place.
    func renderTitle() {
        let fileTitle = viewModel.openFileTitle
        let name = fileTitle ?? String(localized: "Translator", bundle: .appLanguage)
        guard usesCompactLayout else {
            navigationItem.title = name
            guard let fileTitle else {
                navigationItem.titleView = nil
                return
            }
            fileTitleButton.configuration?.title = fileTitle
            if #available(iOS 26, *) {
                fileTitleButton.configuration?.subtitle = viewModel.hasUnsavedChanges ? String(localized: "Edited", bundle: .appLanguage) : nil
            }
            navigationItem.titleView = fileTitleButton
            return
        }
        if viewModel.canChangeLanguages {
            navigationItem.title = name
            navigationItem.titleView = compactLanguageButton
        } else {
            navigationItem.titleView = nil
            navigationItem.title = languagePairTitle
        }
    }

    /// The languages of the current mode, such as “Chinese ↔ English” in Converse.
    var languagePairTitle: String {
        let source = sourceLanguageName
        let target = viewModel.targetLanguage.displayName
        return viewModel.mode == .conversation
            ? String(localized: "\(source) ↔ \(target)", bundle: .appLanguage)
            : String(localized: "\(source) → \(target)", bundle: .appLanguage)
    }

    private var sourceLanguageName: String {
        viewModel.sourceLanguage?.displayName ?? LanguagePickerViewController.autoDetectTitle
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

    /// Show the video inline during the system's transition to the floating window.
    func updatePictureInPictureSource() {
        guard let pictureInPicture else { return }
        if pictureInPicture.showsPreview {
            view.insertSubview(pictureInPicture.sourceView, aboveSubview: isFaceToFaceShown ? faceToFaceView : tableView)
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
        UIAccessibility.post(notification: .announcement, argument: String(localized: "Copied", bundle: .appLanguage))
    }

    func showAlert(_ title: String, message: String) {
        let host = navigationController?.topViewController ?? self
        host.present(UIAlertController.notice(title, message: message), animated: true)
    }
}
