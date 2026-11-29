import AVFAudio
import Foundation
import os
import Synchronization
import TranslatorCore

/// Captures the microphone with `AVAudioEngine` and delivers 100 ms chunks of
/// 16 kHz mono PCM16, which is what Inworld STT expects. Also plays spoken
/// translations through the same engine.
///
/// Recovers by itself from route changes (headphones, Bluetooth, unplugging),
/// and reports interruptions such as phone calls so the session can pause.
///
/// During playback, the microphone stays open on routes that handle echo.
actor MicrophoneCapture: AudioCapturing, SpeechPlaying {
    static let log = Logger(subsystem: "InworldTranslator", category: "audio")

    struct CaptureGraph {
        let id = UUID()
        let engine = AVAudioEngine()
        let player = AVAudioPlayerNode()

        var voiceProcessingEnabled: Bool { engine.inputNode.isVoiceProcessingEnabled }
    }

    let speechFormat = AVAudioFormat(standardFormatWithSampleRate: Double(SpeechAudio.sampleRate), channels: 1)!
    let gate = SpeechGate()
    private let speakerVoiceProcessing: Bool
    private let router: AudioRouter
    var graph: CaptureGraph?
    var playback: PlaybackTracker?
    var converter: PCMConverter?
    var isInterrupted = false
    private var isSessionActive = false
    private var chunks: AsyncStream<AudioChunk>.Continuation?
    private var events: AsyncStream<AudioCaptureEvent>.Continuation?
    private var observers: [any NSObjectProtocol] = []

    init(router: AudioRouter, speakerVoiceProcessing: Bool = true) {
        self.router = router
        self.speakerVoiceProcessing = speakerVoiceProcessing
    }

    // MARK: AudioCapturing

    func start() async throws -> AudioCaptureStream {
        stop()
        guard await Self.requestPermission() else { throw AudioCaptureError.permissionDenied }

        let session = AVAudioSession.sharedInstance()
        do {
            // The router's category keeps the default mode and its gain
            // control, which helps with speakers at different distances.
            try router.prepare(session)
            try session.setPreferredIOBufferDuration(0.02)
            try session.setActive(true)
            isSessionActive = true
            router.activated()
        } catch {
            Self.log.error("Audio session setup failed: \(error.localizedDescription, privacy: .public)")
            stop()
            throw AudioCaptureError.unavailable
        }

        // Five seconds of audio at most. If the network falls that far
        // behind, the oldest audio goes first.
        let (chunkStream, chunkContinuation) = AsyncStream<AudioChunk>.makeStream(bufferingPolicy: .bufferingNewest(50))
        let (eventStream, eventContinuation) = AsyncStream<AudioCaptureEvent>.makeStream()
        chunks = chunkContinuation
        events = eventContinuation

        do {
            try buildGraph()
        } catch {
            Self.log.error("Audio engine failed to start: \(error.localizedDescription, privacy: .public)")
            stop()
            throw AudioCaptureError.unavailable
        }
        router.setRerouteHandler { [weak self] in
            Task { await self?.reroute() }
        }
        return AudioCaptureStream(chunks: chunkStream, events: eventStream)
    }

    func stop() {
        router.setRerouteHandler(nil)
        tearDownGraph()
        if isSessionActive {
            isSessionActive = false
            // Let other apps' audio resume now that the microphone is free.
            router.deactivating()
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
        converter = nil
        gate.reset()
        isInterrupted = false
        chunks?.finish()
        events?.finish()
        chunks = nil
        events = nil
    }

    // MARK: Engine

    /// Builds an engine for the current route. Voice processing cancels the
    /// loudspeaker's echo, but while it's on, iOS won't play to Bluetooth
    /// A2DP headphones. So it stays off when they're in the route.
    private func buildGraph() throws {
        let graph = CaptureGraph()
        // A voice preview uses a playback-only session. The engine is created
        // after recording is active so its input node sees the recording route.
        if speakerVoiceProcessing, !PlaybackRoute.playsToBluetoothHeadphones {
            do {
                try graph.engine.inputNode.setVoiceProcessingEnabled(true)
            } catch {
                Self.log.info("Voice processing unavailable: \(error.localizedDescription, privacy: .public)")
            }
        }
        self.graph = graph
        try startEngine(graph)
        observeSystemEvents(for: graph)
    }

    private func tearDownGraph() {
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
        }
        observers.removeAll()
        cutPlayback()
        guard let graph else { return }
        graph.engine.inputNode.removeTap(onBus: 0)
        graph.engine.stop()
        // Voice processing keeps Bluetooth headphones out of the route until it's off.
        if graph.voiceProcessingEnabled {
            try? graph.engine.inputNode.setVoiceProcessingEnabled(false)
        }
        self.graph = nil
    }

    private func startEngine(_ graph: CaptureGraph) throws {
        let (engine, player) = (graph.engine, graph.player)
        gate.updateRoute(allowsListening: PlaybackRoute.allowsListening(voiceProcessingEnabled: graph.voiceProcessingEnabled))
        let input = engine.inputNode
        input.removeTap(onBus: 0)
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            throw AudioCaptureError.unavailable
        }
        guard let chunks, let converter = PCMConverter(from: format, chunks: chunks, gate: gate) else {
            throw AudioCaptureError.unavailable
        }
        self.converter = converter
        input.installTap(onBus: 0, bufferSize: 2048, format: format) { buffer, _ in
            converter.convert(buffer)
        }
        if player.engine == nil {
            engine.attach(player)
        }
        engine.connect(player, to: engine.mainMixerNode, format: speechFormat)
        engine.prepare()
        try engine.start()
        Self.log.info("Capturing at \(format.sampleRate, privacy: .public) Hz, \(format.channelCount, privacy: .public) ch, voice processing: \(graph.voiceProcessingEnabled, privacy: .public), \(PlaybackRoute.summary, privacy: .public)")
    }

    /// Rebuilds the tap for a new input format and restarts.
    private func restartEngine(captureID: UUID) {
        guard let graph, graph.id == captureID, !isInterrupted else { return }
        Self.log.info("Restarting audio engine after a configuration change")
        cutPlayback()
        graph.engine.stop()
        do {
            try startEngine(graph)
        } catch {
            Self.log.error("Audio engine restart failed: \(error.localizedDescription, privacy: .public)")
            events?.yield(.failed)
        }
    }

    /// Builds a new engine after the input or output choice changes or a
    /// device comes or goes, since that can decide whether voice processing fits.
    private func reroute() {
        guard isSessionActive, chunks != nil, !isInterrupted else { return }
        Self.log.info("Rebuilding audio for a new route")
        tearDownGraph()
        do {
            try router.prepare(AVAudioSession.sharedInstance())
            router.activated()
            try buildGraph()
        } catch {
            Self.log.error("Audio rebuild failed: \(error.localizedDescription, privacy: .public)")
            events?.yield(.failed)
        }
    }

    // MARK: System events

    private func observeSystemEvents(for graph: CaptureGraph) {
        let center = NotificationCenter.default
        let session = AVAudioSession.sharedInstance()
        let captureID = graph.id

        observers.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: session, queue: nil) { [weak self] note in
            let info = note.userInfo ?? [:]
            let type = (info[AVAudioSessionInterruptionTypeKey] as? UInt).flatMap(AVAudioSession.InterruptionType.init)
            let options = (info[AVAudioSessionInterruptionOptionKey] as? UInt).map(AVAudioSession.InterruptionOptions.init) ?? []
            Task { await self?.interruption(type, shouldResume: options.contains(.shouldResume), captureID: captureID) }
        })

        // Headphones, Bluetooth, and other route changes can change the input
        // format. The engine stops itself and posts this notification.
        observers.append(center.addObserver(forName: .AVAudioEngineConfigurationChange, object: graph.engine, queue: nil) { [weak self] _ in
            Task { await self?.restartEngine(captureID: captureID) }
        })

        let voiceProcessingEnabled = graph.voiceProcessingEnabled
        observers.append(center.addObserver(forName: AVAudioSession.routeChangeNotification, object: session, queue: nil) { [gate] note in
            // Update the gate before any asynchronous engine restart.
            gate.updateRoute(allowsListening: PlaybackRoute.allowsListening(voiceProcessingEnabled: voiceProcessingEnabled))
            let reason = (note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt).flatMap(AVAudioSession.RouteChangeReason.init)
            Self.log.info("Audio route changed: \(String(describing: reason?.rawValue), privacy: .public)")
        })

        // The audio server restarted; every audio object is now invalid.
        observers.append(center.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: session, queue: nil) { [weak self] _ in
            Task { await self?.mediaServicesReset(captureID: captureID) }
        })
    }

    private func interruption(_ type: AVAudioSession.InterruptionType?, shouldResume: Bool, captureID: UUID) {
        guard let graph, graph.id == captureID else { return }
        switch type {
        case .began:
            isInterrupted = true
            cutPlayback()
            graph.engine.stop()
            events?.yield(.interruptionBegan)
        case .ended:
            guard isInterrupted else { return }
            isInterrupted = false
            guard shouldResume else {
                events?.yield(.interruptionEnded(resumed: false))
                return
            }
            do {
                try AVAudioSession.sharedInstance().setActive(true)
                router.activated()
                try startEngine(graph)
                events?.yield(.interruptionEnded(resumed: true))
            } catch {
                Self.log.error("Could not resume after interruption: \(error.localizedDescription, privacy: .public)")
                events?.yield(.interruptionEnded(resumed: false))
            }
        default:
            break
        }
    }

    private func mediaServicesReset(captureID: UUID) {
        guard graph?.id == captureID else { return }
        events?.yield(.failed)
    }

    // MARK: Permission

    static func requestPermission() async -> Bool {
        switch AVAudioApplication.shared.recordPermission {
        case .granted: return true
        case .denied: return false
        default: return await AVAudioApplication.requestRecordPermission()
        }
    }
}
