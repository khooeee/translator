import Foundation

extension RunReport {
    /// The saved report. Its field names are read by scripts.
    private struct Payload: Encodable {
        let baseURL: String
        let speed: Double
        let clips: [ClipResult]
        let firstTextLatencyP50: Double?
        let translationLatencyP50: Double?
        let translationLatencyP95: Double?
        let speechToCaptionP50: Double?
        let speechToCaptionP95: Double?
        let reconnects: Int
        let integrityProblems: Int
        let phrasesSpoken: Int
        let speechCharacters: Int
        let speakingRate: Double
        let speechFirstAudioP50: Double?
        let speechFirstAudioP95: Double?
        let speechStartDelayP50: Double?
        let speechStartDelayP95: Double?
        let speechGapP50: Double?
        let speechGapP95: Double?
        let audioSeconds: Double
        let promptTokens: Int
        let completionTokens: Int
        let estimatedCostUSD: Double
        let memoryMegabytes: [Double]
    }

    func write(to url: URL) throws {
        let payload = Payload(
            baseURL: options.baseURL.absoluteString, speed: options.speed, clips: clips,
            firstTextLatencyP50: firstText.p50,
            translationLatencyP50: fullTranslation.p50, translationLatencyP95: fullTranslation.p95,
            speechToCaptionP50: speechToCaption.p50, speechToCaptionP95: speechToCaption.p95,
            reconnects: reconnects, integrityProblems: integrity.problems,
            phrasesSpoken: phrasesSpoken, speechCharacters: speech.characters,
            speakingRate: options.speakingRate,
            speechFirstAudioP50: firstAudio.p50, speechFirstAudioP95: firstAudio.p95,
            speechStartDelayP50: speechStartDelay.p50, speechStartDelayP95: speechStartDelay.p95,
            speechGapP50: speechGap.p50, speechGapP95: speechGap.p95,
            audioSeconds: audioSeconds,
            promptTokens: translation.promptTokens, completionTokens: translation.completionTokens,
            estimatedCostUSD: cost.total, memoryMegabytes: memory.samples.map(\.megabytes)
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(payload).write(to: url)
        print("Report written to \(url.path)")
    }
}
