import AVFAudio
import Foundation
import TranslatorCore

/// Plays spoken translations through the capture engine.
extension MicrophoneCapture {
    func play(_ audio: AsyncThrowingStream<Data, any Error>) async throws {
        guard let graph, !isInterrupted, graph.engine.isRunning else { throw AudioCaptureError.unavailable }
        let (engine, player) = (graph.engine, graph.player)
        if playback != nil { cutPlayback() }
        let tracker = PlaybackTracker()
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
            for try await data in audio {
                guard !tracker.isCancelled else { break }
                pending.append(data)
                let usable = pending.count - pending.count % 2
                guard usable > 0, let buffer = SpeechBuffer.make(pending.prefix(usable), format: speechFormat) else { continue }
                pending.removeFirst(usable)
                // Starting a player on a stopped engine raises an exception.
                guard engine.isRunning else {
                    tracker.cancel()
                    break
                }
                tracker.scheduled()
                player.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { _ in
                    tracker.played()
                }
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

    /// Stops speech at once, for when the engine is about to stop.
    func cutPlayback() {
        playback?.cancel()
        playback = nil
        graph?.player.stop()
        gate.stopPlayback()
    }
}
