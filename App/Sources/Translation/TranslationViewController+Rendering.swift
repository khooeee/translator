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
            UIAccessibility.announce(status.displayName)
        default:
            break
        }
    }

    func renderConnectionStatus() {
        statusView.show(viewModel.status, speaking: viewModel.speaking != nil, compact: usesCompactLayout)
    }

    func configureNotice() {
        noticeView.isHidden = true
        noticeView.translatesAutoresizingMaskIntoConstraints = false
        noticeView.onDismiss = { [weak self] in self?.viewModel.dismissNotice() }
        noticeView.onAction = { [weak self] in
            guard let self, let action = self.viewModel.notice?.action else { return }
            switch action {
            case .openSystemSettings:
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            case .openAPIKeySettings:
                self.openSettings(.apiKey)
            case .chooseSourceLanguage:
                self.openLanguagePicker(.source)
            }
        }
    }

    func render(notice: TranslationViewModel.Notice?) {
        if let notice {
            noticeView.show(notice)
            UIAccessibility.announce(notice.message)
        }
        UIView.animate(withDuration: UIAccessibility.isReduceMotionEnabled ? 0 : 0.2) {
            self.noticeView.isHidden = notice == nil
            self.view.layoutIfNeeded()
        }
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

    func updateEmptyState() {
        tableView.backgroundView = viewModel.phrases.isEmpty ? emptyView : nil
    }

    func copy(_ text: String) {
        guard !text.isEmpty else { return }
        UIPasteboard.general.string = text
        UIAccessibility.announce(String(localized: "Copied", bundle: .appLanguage))
    }

    func showAlert(_ title: String, message: String) {
        let host = navigationController?.topViewController ?? self
        host.present(UIAlertController.notice(title, message: message), animated: true)
    }
}
