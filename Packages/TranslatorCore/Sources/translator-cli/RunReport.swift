import Foundation
import TranslatorCore

/// What a finished run measured, ready to print or save.
struct RunReport {
    let options: Options
    let clips: [ClipResult]
    let phrases: [Phrase]
    let notices: [SessionNotice]
    let reconnects: Int
    let integrity: Integrity
    let translation: MeteredTranslator.Usage
    let speech: MeteredSynthesizer.Usage
    let phrasesSpoken: Int
    let cost: RunCost
    let audioSeconds: Double
    let speechSeconds: Double
    let elapsed: Double
    let memory: MemoryLog

    /// Final transcript to first translated text, and to the whole translation.
    let firstText: Durations
    let fullTranslation: Durations
    /// End of a clip's speech to its last translation.
    let speechToCaption: Durations
    /// Speech request to its first audio.
    let firstAudio: Durations
    /// Translation complete to the start of its speech.
    let speechStartDelay: Durations
    /// Between the starts of spoken phrases.
    let speechGap: Durations

    init(
        options: Options,
        samples: [Manifest.Sample],
        collector: Collector,
        audio: PCMFileAudioSource,
        translation: MeteredTranslator.Usage,
        speech: MeteredSynthesizer.Usage,
        elapsed: Double,
        memory: MemoryLog
    ) {
        self.options = options
        self.translation = translation
        self.speech = speech
        self.elapsed = elapsed
        self.memory = memory
        phrases = collector.phrases.values.sorted { $0.id < $1.id }
        clips = ClipResult.results(for: audio.playback, samples: samples, phrases: phrases)
        notices = collector.notices
        reconnects = collector.statuses.count { $0 == .reconnecting }
        integrity = Integrity(collector: collector)
        phrasesSpoken = collector.speechStarts.count
        audioSeconds = audio.audioSeconds
        speechSeconds = audio.speechSeconds
        cost = RunCost(options: options, audioSeconds: audioSeconds, translation: translation, speech: speech)

        let translated = phrases.filter { $0.english != nil }
        let starts = collector.speechStarts
        firstText = Durations(seconds: translated.compactMap(\.timing.firstTextLatency))
        fullTranslation = Durations(seconds: translated.compactMap(\.timing.translationLatency))
        speechToCaption = Durations(seconds: clips.compactMap(\.speechEndToCaptionSeconds))
        firstAudio = Durations(seconds: speech.firstAudio)
        speechStartDelay = Durations(seconds: starts.compactMap { start in
            collector.phrases[start.id]?.timing.translationCompletedAt.map { start.at.timeIntervalSince($0) }
        })
        speechGap = Durations(seconds: zip(starts, starts.dropFirst()).map { $1.at.timeIntervalSince($0.at) })
    }
}
