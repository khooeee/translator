import AVFAudio
import Foundation
import TranslatorCore

/// Plays spoken translations through the capture engine.
extension MicrophoneCapture {
    func play(
        _ audio: AsyncThrowingStream<SpeechChunk, any Error>,
        onWord: @escaping @Sendable (NSRange?) -> Void
    ) async throws {
        guard let graph, !isInterrupted, graph.engine.isRunning else { throw AudioCaptureError.unavailable }
        let (engine, player) = (graph.engine, graph.player)
        if playback != nil { cutPlayback() }
        let tracker = PlaybackTracker(onWord: onWord)
        playback = tracker
        let listening = PlaybackRoute.allowsListening(voiceProcessingEnabled: graph.voiceProcessingEnabled)
        gate.updateRoute(allowsListening: listening)
        gate.startPlayback()
        _ = converter?.takePeak()
        Self.log.info("Speaking with mic \(listening ? "open" : "muted", privacy: .public), voice processing: \(graph.voiceProcessingEnabled, privacy: .public), \(PlaybackRoute.summary, privacy: .public)")
        defer {
            Self.log.info("Finished speaking; loudest mic input: \(self.converter?.takePeak() ?? 0, format: .fixed(precision: 3), privacy: .public)")
            if playback === tracker { cutPlayback() }
        }

        try await withTaskCancellationHandler {
            // Chunks need not hold whole samples; carry a stray byte over.
            var pending = Data()
            var timeline = SpeechHighlightTimeline()
            for try await chunk in audio {
                guard !tracker.isCancelled else { break }
                timeline.append(chunk.words)
                pending.append(chunk.pcm)
                let usable = pending.count - pending.count % 2
                guard usable > 0 else { continue }
                // Starting a player on a stopped engine raises an exception.
                guard engine.isRunning else {
                    tracker.cancel()
                    break
                }
                let firstFrame = timeline.scheduledFrames
                let boundaries = timeline.schedule(frames: usable / 2)
                let pcm = pending.prefix(usable)
                pending.removeFirst(usable)
                schedule(pcm, from: firstFrame, boundaries: boundaries, on: player, tracker: tracker)
                if !player.isPlaying {
                    player.play()
                }
            }
            await tracker.waitUntilPlayed()
        } onCancel: {
            tracker.cancel()
        }
        try Task.checkCancellation()
    }

    private func schedule(
        _ pcm: Data,
        from firstFrame: Int,
        boundaries: [SpeechHighlightTimeline.Boundary],
        on player: AVAudioPlayerNode,
        tracker: PlaybackTracker
    ) {
        var offset = pcm.startIndex
        func scheduleTo(_ end: Int, boundary: SpeechHighlightTimeline.Boundary? = nil) {
            defer { offset = end }
            guard let buffer = SpeechBuffer.make(pcm[offset..<end], format: speechFormat) else { return }
            tracker.scheduled()
            player.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { _ in
                tracker.played(through: boundary)
            }
        }

        // End buffers at word boundaries so changes follow the audible output,
        // including route latency and gaps when another chunk is still downloading.
        for boundary in boundaries {
            scheduleTo(pcm.startIndex + (boundary.frame - firstFrame) * 2, boundary: boundary)
        }
        if offset < pcm.endIndex { scheduleTo(pcm.endIndex) }
    }

    /// Stops speech at once, for when the engine is about to stop.
    func cutPlayback() {
        playback?.cancel()
        playback = nil
        graph?.player.stop()
        gate.stopPlayback()
    }
}
