import AVFAudio
import Foundation

/// Rebuilds capture for a new route.
///
/// While voice processing is on, iOS keeps Bluetooth A2DP headphones out of
/// the route, so AirPods that connect mid-session wouldn't show up there, and
/// checking the route right after turning it off still finds them missing.
/// So a rebuild starts without voice processing, which lets them in, and
/// turns it back on only if none joined once the route settles.
extension MicrophoneCapture {
    /// How long Bluetooth headphones get to join the route.
    static let routeSettleTime: Duration = .seconds(2)

    /// Builds a new engine after the input or output choice changes or a
    /// device comes or goes, since that can decide whether voice processing fits.
    func reroute() {
        guard canRebuild else { return }
        Self.log.info("Rebuilding audio for a new route")
        rebuild(voiceProcessing: false)
        guard let id = graph?.id else { return }
        Task { [weak self] in await self?.restoreVoiceProcessing(graphID: id) }
    }

    /// Turns voice processing back on if the route settled without Bluetooth headphones.
    private func restoreVoiceProcessing(graphID: UUID) async {
        try? await Task.sleep(for: Self.routeSettleTime)
        // A rebuild would cut the translation. Without voice processing, the
        // microphone is muted while it plays, so there's no echo meanwhile.
        while playback != nil, graph?.id == graphID {
            try? await Task.sleep(for: .milliseconds(250))
        }
        guard canRebuild, let graph, graph.id == graphID,
              !graph.voiceProcessingEnabled, routeWantsVoiceProcessing else { return }
        Self.log.info("No Bluetooth headphones joined; turning voice processing back on")
        rebuild(voiceProcessing: true)
    }

    private var canRebuild: Bool {
        isSessionActive && chunks != nil && !isInterrupted
    }

    private func rebuild(voiceProcessing: Bool) {
        tearDownGraph()
        do {
            try router.prepare(AVAudioSession.sharedInstance())
            router.activated()
            try buildGraph(voiceProcessing: voiceProcessing)
        } catch {
            Self.log.error("Audio rebuild failed: \(error.localizedDescription, privacy: .public)")
            events?.yield(.failed)
        }
    }
}
