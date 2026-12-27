/// What a run cost in USD, at the prices in its options.
struct RunCost {
    let stt: Double
    let llm: Double
    let tts: Double
    let perHour: Double

    var total: Double { stt + llm + tts }

    init(options: Options, audioSeconds: Double, translation: MeteredTranslator.Usage, speech: MeteredSynthesizer.Usage) {
        stt = audioSeconds / 3600 * options.sttPricePerHour
        llm = Double(translation.promptTokens) / 1e6 * options.inputPricePerMillion
            + Double(translation.completionTokens) / 1e6 * options.outputPricePerMillion
        tts = Double(speech.characters) / 1e6 * options.ttsPricePerMillion
        perHour = audioSeconds > 0 ? (stt + llm + tts) / audioSeconds * 3600 : 0
    }
}
