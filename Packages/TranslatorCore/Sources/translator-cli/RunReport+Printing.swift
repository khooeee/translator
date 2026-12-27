import Foundation
import TranslatorCore

extension RunReport {
    func printSummary() {
        printClips()
        print("\n=== Summary ===")
        printRecognition()
        printLatency()
        printIntegrity()
        if options.speak { printSpeech() }
        printUsage()
    }

    private func printClips() {
        print("\n=== Per clip ===")
        print("id                       lang  detected   CER     phrases  speech→caption")
        for clip in clips {
            let detected = clip.detectedLanguages.isEmpty ? "–" : Set(clip.detectedLanguages).sorted().joined(separator: ",")
            let flag = clip.isLanguageDetected ? " " : "✗"
            let metrics = String(format: " %5.1f%%  %7d  ", clip.characterErrorRate * 100, clip.phrases)
            print(pad(clip.id, 24) + " " + pad(clip.expectedLanguage, 5) + " " + flag + pad(detected, 9) + metrics
                + Durations.milliseconds(clip.speechEndToCaptionSeconds))
        }
    }

    private func printRecognition() {
        let translated = phrases.count { $0.english != nil }
        let unavailable = phrases.count { if case .unavailable = $0.translation { true } else { false } }
        let errorRates = clips.map(\.characterErrorRate)
        let mean = errorRates.reduce(0, +) / Double(max(1, errorRates.count))
        print("Clips: \(clips.count), phrases: \(phrases.count), translated: \(translated), without translation: \(unavailable)")
        print("Language detected as expected: \(clips.count(where: \.isLanguageDetected))/\(clips.count)")
        print(String(format: "Recognition CER: median %.1f%%, mean %.1f%%", (errorRates.percentile(0.5) ?? 0) * 100, mean * 100))
    }

    private func printLatency() {
        print("Final transcript → first English text: \(firstText)")
        print("Final transcript → complete English:   \(fullTranslation)")
        print("End of speech → complete English:      \(speechToCaption)")
    }

    private func printIntegrity() {
        let noticeList = notices.isEmpty ? "none" : notices.map { "\($0)" }.joined(separator: ", ")
        let spoken = options.speak ? ", spoken out of order \(integrity.spokenOutOfOrder)" : ""
        print("Reconnects: \(reconnects), notices: \(noticeList)")
        print("Integrity: \(integrity.problems == 0 ? "ok" : "PROBLEMS") — new phrases out of order \(integrity.outOfOrder), changed after settling \(integrity.changedAfterSettling), final reopened \(integrity.reopened), unsettled after Stop \(integrity.unsettled)\(spoken)")
    }

    private func printSpeech() {
        print("Speech: \(phrasesSpoken) phrases spoken, \(speech.requests) requests (\(speech.failures) failed), \(speech.characters) characters, " + String(format: "%.0fs of audio", speechSeconds))
        print("Speech request → first audio: \(firstAudio)")
        print("Speech speed: \(options.speakingRate)×")
        print("Translation complete → speech start: \(speechStartDelay)")
        print("Time between spoken phrases: \(speechGap)")
    }

    private func printUsage() {
        let models = translation.models.map { "\($0.key) ×\($0.value)" }.sorted().joined(separator: ", ")
        let ttsCost = options.speak ? String(format: " + TTS $%.4f", cost.tts) : ""
        print(String(format: "Audio streamed: %.0fs; session wall time: %.0fs", audioSeconds, elapsed))
        print("Translation requests: \(translation.requests), tokens in/out: \(translation.promptTokens)/\(translation.completionTokens), models: \(models)")
        print(String(format: "Estimated cost: STT $%.4f + LLM $%.4f", cost.stt, cost.llm) + ttsCost
            + String(format: " = $%.4f (≈ $%.3f per hour of streaming)", cost.total, cost.perHour))
        print("Memory (MB resident): " + memory.samples.map { String(format: "%.0fs %.1f", $0.seconds, $0.megabytes) }.joined(separator: " · "))
    }

    private func pad(_ text: String, _ width: Int) -> String {
        text.padding(toLength: max(width, text.count), withPad: " ", startingAt: 0)
    }
}
