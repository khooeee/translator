import AVFAudio
import TranslatorCore

/// Plays one voice's sample at a time, keeping downloaded samples for replay.
@MainActor
final class VoicePreviewPlayer: NSObject {
    typealias Voice = InworldClient.Voice

    /// The voice being loaded or played.
    private(set) var voiceID: Voice.ID?
    /// A preview started or stopped.
    var onChange: (() -> Void)?
    /// A preview couldn't play, with what to tell the user.
    var onFailure: ((String) -> Void)?

    private let client: InworldClient
    private let canPlay: () -> Bool
    private let cache = NSCache<NSString, NSData>()
    private var loading: Task<Void, Never>?
    private var player: AVAudioPlayer?

    init(client: InworldClient, canPlay: @escaping () -> Bool) {
        self.client = client
        self.canPlay = canPlay
        cache.totalCostLimit = 8 * 1024 * 1024
    }

    deinit {
        loading?.cancel()
    }

    func toggle(_ id: Voice.ID) {
        if voiceID == id {
            stop()
            return
        }
        guard canPlay() else {
            onFailure?(String(localized: "Stop listening before playing a voice preview.", bundle: .appLanguage))
            return
        }
        stop()
        voiceID = id
        onChange?()
        let cached = cache.object(forKey: id as NSString) as Data?
        loading = Task { [weak self, client] in
            do {
                let data: Data
                if let cached {
                    data = cached
                } else {
                    data = try await client.voicePreview(id: id)
                }
                guard let self, !Task.isCancelled else { return }
                loading = nil
                guard canPlay() else {
                    stop()
                    return
                }
                try play(data)
                cache.setObject(data as NSData, forKey: id as NSString, cost: data.count)
            } catch {
                guard let self, !Task.isCancelled else { return }
                fail()
            }
        }
    }

    func stop() {
        guard voiceID != nil else { return }
        voiceID = nil
        loading?.cancel()
        loading = nil
        if let player {
            player.stop()
            self.player = nil
            if canPlay() {
                try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            }
        }
        onChange?()
    }

    private func play(_ data: Data) throws {
        let player = try AVAudioPlayer(data: data)
        let audio = AVAudioSession.sharedInstance()
        try audio.setCategory(.playback, mode: .default, options: .mixWithOthers)
        try audio.setActive(true)
        self.player = player
        player.delegate = self
        guard player.play() else { throw ServiceError.invalidResponse }
    }

    private func fail() {
        stop()
        onFailure?(String(localized: "Try this voice again or choose another voice.", bundle: .appLanguage))
    }
}

extension VoicePreviewPlayer: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let finishedPlayerID = ObjectIdentifier(player)
        Task { @MainActor [weak self] in
            guard let self, let currentPlayer = self.player, ObjectIdentifier(currentPlayer) == finishedPlayerID else { return }
            if flag { stop() } else { fail() }
        }
    }
}
