import Foundation
import Testing
@testable import TranslatorCore

struct CaptionSentenceTests {
    @Test(arguments: ListeningMode.allCases)
    func combinesRecognitionTurnsIntoOneCaption(mode: ListeningMode) async {
        let fixture = Fixture(mode: mode)
        await fixture.send(.final("I thought we could"))
        let open = await fixture.session.current
        #expect(open?.sourceText == "I thought we could")
        #expect(await fixture.finalized.isEmpty)

        await fixture.send(.interim("go on Friday"))
        #expect(await fixture.session.current?.sourceText == "I thought we could go on Friday")
        await fixture.send(.final("go on Saturday."))

        let captions = await fixture.finalized
        #expect(captions.map(\.sourceText) == ["I thought we could go on Saturday."])
        #expect(captions.first?.id == open?.id)
        #expect(await fixture.session.current == nil)
    }

    @Test func keepsTheStartOfTheNextSentenceForItsOwnCaption() async {
        let fixture = Fixture(mode: .speech)
        await fixture.send(.interim("We met Dr. Ramos at 2.5. She told"))
        let opening = await fixture.session.current
        await fixture.send(.final("We met Dr. Ramos at 2.5. She told"))
        let next = await fixture.session.current

        #expect(await fixture.finalized.map(\.sourceText) == ["We met Dr. Ramos at 2.5."])
        #expect(next?.sourceText == "She told")
        #expect(next?.id != opening?.id)

        await fixture.send(.final("us to come back tomorrow."))
        let captions = await fixture.finalized
        #expect(captions.map(\.sourceText) == ["We met Dr. Ramos at 2.5.", "She told us to come back tomorrow."])
        #expect(captions.last?.id == next?.id)
    }

    @Test func recognizesSentenceBoundariesWithoutSpaces() async {
        let fixture = Fixture(mode: .speech)
        await fixture.send(.final("第一句说完了。第二句还"))
        await fixture.send(.final("没有说完。"))

        #expect(await fixture.finalized.map(\.sourceText) == ["第一句说完了。", "第二句还没有说完。"])
    }

    @Test func keepsWaitingWhenSpeechResumesBeforeAnInterimArrives() async {
        let fixture = Fixture(mode: .conversation)
        await fixture.send(.final("I thought we could"))
        await fixture.send(.speechStarted)
        await fixture.flushAfterPause()
        #expect(await fixture.finalized.isEmpty)

        await fixture.send(.speechStopped)
        await fixture.flushAfterPause()
        #expect(await fixture.finalized.map(\.sourceText) == ["I thought we could"])
        #expect(await fixture.session.current == nil)
    }

    @Test func keepsDifferentConversationLanguagesInSeparateCaptions() async {
        let fixture = Fixture(mode: .conversation, source: .spanish)
        await fixture.send(.final("Me gustaría saber si podemos"))
        await fixture.send(.final("Please wait for me outside."))

        #expect(await fixture.finalized.map(\.sourceText) == [
            "Me gustaría saber si podemos", "Please wait for me outside.",
        ])
    }

    private struct Fixture {
        let session: TranslationSession
        let languages: TranslationSession.Languages
        let time = Date(timeIntervalSince1970: 1)

        init(mode: ListeningMode, source: TranslationLanguage? = nil) {
            let stub = SessionDependencies()
            let time = self.time
            session = TranslationSession(
                audio: stub, connector: stub, credentials: InworldClient(apiKey: { "test" }),
                translator: stub, connectivity: stub, now: { time }
            )
            languages = .init(source: source, target: .english, mode: mode)
        }

        func send(_ event: STTEvent) async {
            await session.handle(event, connectionID: 0, runID: 0, languages: languages)
        }

        func flushAfterPause() async {
            await session.flushHeldPhraseIfQuiet(at: time.addingTimeInterval(2), pause: .seconds(1), languages: languages, runID: 0)
        }

        var finalized: [Phrase] {
            get async { await session.translating.values.sorted { $0.id < $1.id } }
        }
    }
}

private struct SessionDependencies: AudioCapturing, STTConnecting, Translating, ConnectivityMonitoring {
    func start() async throws -> AudioCaptureStream { throw AudioCaptureError.unavailable }
    func stop() async {}
    func connect(credential: STTCredential, configuration: STTConfiguration) async throws -> any STTConnection {
        throw STTConnectionError.connectFailed
    }
    func translate(_ request: TranslationRequest) -> AsyncThrowingStream<TranslationUpdate, Error> {
        AsyncThrowingStream { continuation in
            continuation.yield(.completed(translation: request.text, language: request.sourceLanguage?.rawValue))
            continuation.finish()
        }
    }
    func updates() -> AsyncStream<Bool> { AsyncStream { $0.finish() } }
}
