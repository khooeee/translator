import AVKit
import Synchronization
import TranslatorCore
import UIKit

/// Presents the live caption list as video frames through the system's floating window.
@MainActor
final class CaptionPictureInPicture: NSObject {
    private enum Phase {
        case idle, preparing, starting, active, stopping
    }

    final class SourceView: UIView {
        override class var layerClass: AnyClass { AVSampleBufferDisplayLayer.self }

        var videoLayer: AVSampleBufferDisplayLayer { layer as! AVSampleBufferDisplayLayer }
    }

    let sourceView = SourceView()
    var onStateChanged: (() -> Void)?
    var onStartFailed: (() -> Void)?

    var isEngaged: Bool { phase != .idle }
    var needsCaptionUpdates: Bool { automaticStartEnabled || isEngaged }
    var showsPreview: Bool { phase == .preparing || phase == .starting }

    private lazy var controller: AVPictureInPictureController = {
        let source = AVPictureInPictureController.ContentSource(
            sampleBufferDisplayLayer: sourceView.videoLayer, playbackDelegate: self
        )
        let controller = AVPictureInPictureController(contentSource: source)
        controller.delegate = self
        controller.requiresLinearPlayback = true
        return controller
    }()

    private var phase = Phase.idle {
        didSet { onStateChanged?() }
    }
    private var automaticStartEnabled = false
    private var manualStartDeadline: ContinuousClock.Instant?
    private let paused = Mutex(false)
    private var feed: Task<Void, Never>?
    private var content = CaptionFrame.Content(rows: [], emptyText: "")
    private var frame: CaptionFrame?

    static func makeIfSupported() -> CaptionPictureInPicture? {
        AVPictureInPictureController.isPictureInPictureSupported() ? CaptionPictureInPicture() : nil
    }

    private override init() {
        super.init()
        sourceView.isUserInteractionEnabled = false
        sourceView.accessibilityElementsHidden = true
        sourceView.clipsToBounds = true
        sourceView.layer.cornerRadius = 12
        sourceView.videoLayer.videoGravity = .resizeAspect
    }

    func update(phrases: [Phrase], speaking: PhraseID?, spokenWord: NSRange?, emptyText: String) {
        // Six rows cover the canvas even when each has only one line.
        let rows = phrases.suffix(6).map { phrase in
            let isSpeaking = phrase.id == speaking
            return CaptionFrame.Row(phrase: phrase, isSpeaking: isSpeaking, spokenWord: isSpeaking ? spokenWord : nil)
        }
        let next = CaptionFrame.Content(rows: rows, emptyText: rows.isEmpty ? emptyText : "")
        guard next != content else { return }
        let wordChanged = rows.first(where: \.isSpeaking)?.spokenWord != content.rows.first(where: \.isSpeaking)?.spokenWord
        content = next
        if !paused.withLock({ $0 }) {
            frame = nil
            if wordChanged, phase == .active { enqueueFrame() }
        }
    }

    func toggle() {
        if isEngaged {
            stop()
        } else {
            start()
        }
    }

    func setAutomaticStartEnabled(_ enabled: Bool) {
        guard automaticStartEnabled != enabled else { return }
        automaticStartEnabled = enabled
        controller.canStartPictureInPictureAutomaticallyFromInline = enabled
        guard phase == .idle else { return }
        if enabled {
            resetPlayback()
            startFeeding()
        } else {
            stopFeeding()
        }
    }

    private func start() {
        guard sourceView.window != nil else { return }
        manualStartDeadline = ContinuousClock.now + .seconds(3)
        phase = .preparing
        resetPlayback()
        startFeeding()
    }

    private func startFeeding() {
        sendFrame()
        guard feed == nil else { return }
        feed = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled, let self else { return }
                self.sendFrame()
            }
        }
    }

    func stop() {
        switch phase {
        case .preparing:
            finish()
        case .starting:
            // AVKit can only stop after the start animation completes.
            phase = .stopping
        case .active:
            phase = .stopping
            controller.stopPictureInPicture()
        case .idle, .stopping:
            break
        }
    }

    private func finish() {
        manualStartDeadline = nil
        phase = .idle
        if automaticStartEnabled {
            resetPlayback()
        } else {
            stopFeeding()
        }
    }

    private func resetPlayback() {
        paused.withLock { $0 = false }
        frame = nil
        controller.invalidatePlaybackState()
    }

    private func stopFeeding() {
        feed?.cancel()
        feed = nil
        frame = nil
        sourceView.videoLayer.sampleBufferRenderer.flush(removingDisplayedImage: true, completionHandler: nil)
    }

    private func sendFrame() {
        let layer = sourceView.videoLayer
        if phase == .idle {
            // Keep an inline frame ready for AVKit while Translator is onscreen.
            guard let state = sourceView.window?.windowScene?.activationState,
                  state == .foregroundActive || state == .foregroundInactive,
                  frame == nil || !layer.isReadyForDisplay || layer.sampleBufferRenderer.requiresFlushToResumeDecoding else { return }
        }
        enqueueFrame()
        if phase == .preparing, let manualStartDeadline {
            if layer.isReadyForDisplay, controller.isPictureInPicturePossible {
                phase = .starting
                controller.startPictureInPicture()
            } else if ContinuousClock.now >= manualStartDeadline {
                finish()
                onStartFailed?()
            }
        }
    }

    private func enqueueFrame() {
        let renderer = sourceView.videoLayer.sampleBufferRenderer
        if renderer.requiresFlushToResumeDecoding { renderer.flush() }
        guard renderer.isReadyForMoreMediaData else { return }
        if frame == nil { frame = CaptionFrame(content: content) }
        if let buffer = frame?.makeSampleBuffer() { renderer.enqueue(buffer) }
    }
}

extension CaptionPictureInPicture: AVPictureInPictureControllerDelegate, AVPictureInPictureSampleBufferPlaybackDelegate {
    nonisolated func pictureInPictureControllerWillStartPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        Task { @MainActor in
            // A system start can arrive while a manual start is waiting for a frame.
            guard phase == .idle || phase == .preparing else { return }
            manualStartDeadline = nil
            phase = automaticStartEnabled ? .starting : .stopping
        }
    }

    nonisolated func pictureInPictureControllerDidStartPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        Task { @MainActor in
            manualStartDeadline = nil
            if phase == .idle && !automaticStartEnabled { phase = .stopping }
            if phase == .stopping {
                controller.stopPictureInPicture()
            } else {
                phase = .active
            }
        }
    }

    nonisolated func pictureInPictureControllerDidStopPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        Task { @MainActor in finish() }
    }

    nonisolated func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController, failedToStartPictureInPictureWithError error: any Error
    ) {
        Task { @MainActor in
            let showFailure = manualStartDeadline != nil && phase != .stopping
            finish()
            if showFailure { onStartFailed?() }
        }
    }

    nonisolated func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void
    ) {
        // The original caption list is already the main screen.
        completionHandler(true)
    }

    nonisolated func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController, setPlaying playing: Bool) {
        Task { @MainActor in
            guard isEngaged else { return }
            paused.withLock { $0 = !playing }
            if playing { frame = nil }
            controller.invalidatePlaybackState()
        }
    }

    nonisolated func pictureInPictureControllerIsPlaybackPaused(_ pictureInPictureController: AVPictureInPictureController) -> Bool {
        paused.withLock { $0 }
    }

    nonisolated func pictureInPictureControllerTimeRangeForPlayback(_ pictureInPictureController: AVPictureInPictureController) -> CMTimeRange {
        CMTimeRange(start: .zero, duration: .positiveInfinity)
    }

    nonisolated func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController, didTransitionToRenderSize newRenderSize: CMVideoDimensions
    ) {
        // AVKit scales this fixed-aspect caption layout when the window is resized.
    }

    nonisolated func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController, skipByInterval skipInterval: CMTime, completion: @escaping () -> Void
    ) {
        completion()
    }
}
