import Synchronization
import Testing
@testable import TranslatorCore

struct ConversationContextTests {
    @Test func routesWithoutHistoryAndTranslatesWithTheLastThreeOriginals() async throws {
        let phrases: [(String, TranslationLanguage)] = [
            ("這是我第一次來這裡。", .chinese),
            ("我都係第一次嚟。", .cantonese),
            ("你知道圖書館在哪裡嗎？", .chinese),
            ("喺嗰間咖啡店隔籬。", .cantonese),
            ("我知道了，謝謝。", .chinese),
        ]
        let translator = RecordingTranslator(languages: Dictionary(uniqueKeysWithValues: phrases))
        let pipeline = TranslationPipeline(translator: translator)
        for (index, phrase) in phrases.enumerated() {
            await pipeline.submit(
                id: PhraseID(index + 1), text: phrase.0,
                sourceLanguage: .chinese, targetLanguage: .cantonese, bidirectional: true
            )
        }
        await pipeline.waitUntilIdle()

        let requests = translator.requests.withLock { $0 }.filter { $0.text == phrases[4].0 }
        try #require(requests.count == 2)
        #expect(requests[0].bidirectional)
        #expect(requests[0].context.isEmpty)
        #expect(!requests[1].bidirectional)
        #expect(requests[1].sourceLanguage == .chinese)
        #expect(requests[1].targetLanguage == .cantonese)
        #expect(requests[1].context == phrases[1...3].map { .init(source: $0.0, translation: nil) })

        await pipeline.beginConversation(at: PhraseID(6))
        await pipeline.submit(
            id: PhraseID(6), text: phrases[1].0, sourceLanguage: .chinese,
            targetLanguage: .cantonese, bidirectional: true
        )
        await pipeline.waitUntilIdle()
        let firstRequest = try #require(translator.requests.withLock { $0.last })
        #expect(firstRequest.text == phrases[1].0)
        #expect(firstRequest.bidirectional)
        #expect(firstRequest.context.isEmpty)
    }
}

private final class RecordingTranslator: Translating {
    let requests = Mutex<[TranslationRequest]>([])
    private let languages: [String: TranslationLanguage]

    init(languages: [String: TranslationLanguage]) {
        self.languages = languages
    }

    func translate(_ request: TranslationRequest) -> AsyncThrowingStream<TranslationUpdate, Error> {
        requests.withLock { $0.append(request) }
        let language = languages[request.text]?.rawValue
        return AsyncThrowingStream { continuation in
            if let language { continuation.yield(.language(language)) }
            continuation.yield(.completed(translation: "OK", language: language))
            continuation.finish()
        }
    }
}
