import AVFAudio
import Foundation
import os
import Synchronization

/// Applies the user's input and output choice to the audio session, and
/// keeps it applied as headphones come and go.
final class AudioRouter: Sendable {
    private static let log = Logger(subsystem: "InworldTranslator", category: "audio")

    private struct State {
        var choice: AudioRouteChoice
        var isActive = false
        /// Whether sound was moved to the loudspeaker. iOS drops this on
        /// most route changes, so the route itself is checked before acting.
        var requestedSpeaker = false
        /// The headphones last seen in the route. The route hides them while
        /// sound is moved to the loudspeaker.
        var lastHeadphones: AudioDevices.Headphones?
    }

    private let state: Mutex<State>
    private nonisolated(unsafe) let defaults: UserDefaults
    private nonisolated(unsafe) var observer: (any NSObjectProtocol)?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        state = Mutex(State(choice: AudioRouteChoice(defaults: defaults)))
        observer = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: AVAudioSession.sharedInstance(),
            queue: nil
        ) { [weak self] note in
            let reason = (note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt).flatMap(AVAudioSession.RouteChangeReason.init)
            self?.routeChanged(reason)
        }
    }

    var choice: AudioRouteChoice { state.withLock { $0.choice } }

    /// What's connected now, for the menu.
    func devices() -> AudioDevices {
        let session = AVAudioSession.sharedInstance()
        let (isActive, options) = state.withLock { ($0.isActive, $0.choice.categoryOptions) }
        // iOS lists microphones only for a recording category. Setting one
        // while idle doesn't affect other apps' audio.
        if !isActive, session.category != .playAndRecord || session.categoryOptions != options {
            try? session.setCategory(.playAndRecord, mode: .default, options: options)
        }
        return currentDevices(session)
    }

    func select(_ input: AudioRouteChoice.Input) {
        update { $0.select(input) }
    }

    func select(_ output: AudioRouteChoice.Output) {
        update { $0.select(output) }
    }

    // MARK: Capture

    /// Sets the category for the current choice, before the session activates.
    func prepare(_ session: AVAudioSession) throws {
        try session.setCategory(.playAndRecord, mode: .default, options: choice.categoryOptions)
    }

    /// Picks the microphone and speaker once the session is active.
    func activated() {
        state.withLock { $0.isActive = true }
        applyPorts()
    }

    /// Call before deactivating, so no speaker override outlives the session.
    func deactivating() {
        let requested = state.withLock { state in
            defer {
                state.isActive = false
                state.requestedSpeaker = false
            }
            return state.requestedSpeaker
        }
        if requested {
            try? AVAudioSession.sharedInstance().overrideOutputAudioPort(.none)
        }
    }

    // MARK: Applying

    private func update(_ change: (inout AudioRouteChoice) -> Void) {
        let (old, new, isActive) = state.withLock { state in
            let old = state.choice
            change(&state.choice)
            return (old, state.choice, state.isActive)
        }
        guard new != old else { return }
        new.save(to: defaults)
        Self.log.info("Audio choice: input \(new.input.rawValue, privacy: .public), output \(new.output.rawValue, privacy: .public)")
        guard isActive else { return }
        if new.categoryOptions != old.categoryOptions {
            do {
                try AVAudioSession.sharedInstance().setCategory(.playAndRecord, mode: .default, options: new.categoryOptions)
            } catch {
                Self.log.error("Audio category change failed: \(error.localizedDescription, privacy: .public)")
            }
        }
        applyPorts()
    }

    private func routeChanged(_ reason: AVAudioSession.RouteChangeReason?) {
        let isActive = state.withLock { state in
            if reason == .oldDeviceUnavailable { state.lastHeadphones = nil }
            return state.isActive
        }
        let session = AVAudioSession.sharedInstance()
        _ = currentDevices(session)
        // An override is this app's own change, or the user's in Control
        // Center. Either way, there's nothing to undo.
        if isActive, reason != .override { applyPorts() }
    }

    /// Chooses the microphone and output for the active session. Calls into
    /// the session only when something differs, since each call changes the route.
    private func applyPorts() {
        let session = AVAudioSession.sharedInstance()
        let choice = self.choice
        let devices = currentDevices(session)

        let microphone: AVAudioSessionPortDescription? = switch choice.input {
        case .builtIn: session.availableInputs?.first { $0.portType == .builtInMic }
        case .headset: nil // the system default: the newest headset
        }
        if session.preferredInput?.uid != microphone?.uid {
            do {
                try session.setPreferredInput(microphone)
            } catch {
                Self.log.error("Choosing the microphone failed: \(error.localizedDescription, privacy: .public)")
            }
        }

        let wantsSpeaker = choice.overridesToSpeaker && devices.headphones != nil
        let onSpeaker = session.currentRoute.outputs.contains { $0.portType == .builtInSpeaker }
        let requested = state.withLock { $0.requestedSpeaker }
        let port: AVAudioSession.PortOverride
        if wantsSpeaker, !onSpeaker {
            port = .speaker
        } else if !wantsSpeaker, requested {
            port = .none
        } else {
            return
        }
        do {
            try session.overrideOutputAudioPort(port)
            state.withLock { $0.requestedSpeaker = port == .speaker }
            Self.log.info("Audio route applied: \(PlaybackRoute.summary, privacy: .public)")
        } catch {
            Self.log.error("Choosing the speaker failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func currentDevices(_ session: AVAudioSession) -> AudioDevices {
        let route = session.currentRoute
        let seen = AudioDevices.headphones(in: route)
        let onSpeaker = route.outputs.contains { $0.portType == .builtInSpeaker }
        let hidden = state.withLock { state in
            if let seen { state.lastHeadphones = seen }
            return state.requestedSpeaker && onSpeaker ? state.lastHeadphones : nil
        }
        return AudioDevices.current(in: session, hiddenHeadphones: hidden)
    }
}
