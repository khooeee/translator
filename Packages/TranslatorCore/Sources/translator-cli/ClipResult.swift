import Foundation
import TranslatorCore

/// How one clip came out: what was recognized and translated, against what
/// was said.
struct ClipResult: Encodable {
    let id: String
    let expectedLanguage: String
    let detectedLanguages: [String]
    let reference: String
    let recognized: String
    let characterErrorRate: Double
    let referenceEnglish: String
    let english: String
    let phrases: Int
    let speechEndToCaptionSeconds: Double?

    var isLanguageDetected: Bool { detectedLanguages.contains(expectedLanguage) }

    init(sample: Manifest.Sample, playback: PCMFileAudioSource.Playback, phrases: [Phrase]) {
        id = sample.id
        expectedLanguage = sample.language
        detectedLanguages = phrases.compactMap(\.languageCode)
        reference = sample.text
        recognized = phrases.map(\.sourceText).joined(separator: " ")
        characterErrorRate = RecognitionErrorRate.between(reference, and: recognized)
        referenceEnglish = sample.english
        english = phrases.compactMap(\.english).joined(separator: " ")
        self.phrases = phrases.count
        speechEndToCaptionSeconds = playback.endedAt.flatMap { ended in
            phrases.compactMap(\.timing.translationCompletedAt).max()?.timeIntervalSince(ended)
        }
    }

    /// One result per clip played. A phrase belongs to the clip that was
    /// playing when it was first heard.
    static func results(
        for playback: [PCMFileAudioSource.Playback],
        samples: [Manifest.Sample],
        phrases: [Phrase]
    ) -> [ClipResult] {
        let samplesByID = Dictionary(samples.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let phrasesByClip = Dictionary(grouping: phrases) { phrase in
            playback.lastIndex { $0.startedAt <= phrase.timing.startedAt } ?? 0
        }
        return playback.enumerated().compactMap { index, clip in
            samplesByID[clip.id].map {
                ClipResult(sample: $0, playback: clip, phrases: phrasesByClip[index] ?? [])
            }
        }
    }
}
