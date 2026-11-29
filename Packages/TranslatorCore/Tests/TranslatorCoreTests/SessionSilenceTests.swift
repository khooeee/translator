import Foundation
import Synchronization
import Testing
@testable import TranslatorCore

struct SessionSilenceTests {
    @Test(arguments: ListeningMode.allCases)
    func silenceStopsSpeechButConverseCaptionsTheNextTurn(mode: ListeningMode) async throws {
        let audio = TestAudio()
        let start = Date()
        let clock = Mutex(start)
        let (timerChecks, checked) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
        let session = TranslationSession(
            audio: audio, connector: audio, credentials: InworldClient(apiKey: { "test" }),
            translator: audio, connectivity: audio, now: {
                let time = clock.withLock { $0 }
                if time > start { checked.yield(()) }
                return time
            }
        )
        await session.start(sourceLanguage: .spanish, mode: mode)
        do {
            try await waitForEvent(in: session) { $0 == .status(.listening) }
            clock.withLock { $0 = start.addingTimeInterval(181) }
            try await withTimeout(.seconds(2)) {
                for await _ in timerChecks { return }
                throw TimeoutError()
            }

            switch mode {
            case .conversation:
                try #require(await session.status == .listening)
                audio.chunks.continuation.yield(AudioChunk(pcm: Data([0, 0]), level: 0.5))
                try await waitForEvent(in: session) { event in
                    guard case .phrase(let phrase) = event else { return false }
                    return phrase.sourceState == .final && phrase.sourceText == "Hola."
                }
            case .speech:
                try await waitForEvent(in: session) { $0 == .notice(.stoppedAfterSilence) }
                try await waitForEvent(in: session) { $0 == .status(.idle) }
            }
        } catch {
            await session.stop()
            throw error
        }
        await session.stop()
    }

    private func waitForEvent(
        in session: TranslationSession, matching: @escaping @Sendable (SessionEvent) -> Bool
    ) async throws {
        try await withTimeout(.seconds(2)) {
            for await event in session.events where matching(event) { return }
            throw TimeoutError()
        }
    }
}

private struct TestAudio: AudioCapturing, STTConnecting, STTConnection, Translating, ConnectivityMonitoring {
    let chunks = AsyncStream<AudioChunk>.makeStream()
    let recognition = AsyncThrowingStream<STTEvent, Error>.makeStream()
    var events: AsyncThrowingStream<STTEvent, Error> { recognition.stream }

    func start() async throws -> AudioCaptureStream {
        AudioCaptureStream(chunks: chunks.stream, events: AsyncStream { $0.finish() })
    }

    func stop() async { chunks.continuation.finish() }
    func connect(credential: STTCredential, configuration: STTConfiguration) async throws -> any STTConnection { self }
    func send(audio: Data) async throws { recognition.continuation.yield(.final("Hola.")) }
    func endTurn() async throws {}
    func finish(timeout: Duration) async { cancel() }
    func cancel() { recognition.continuation.finish() }
    func updates() -> AsyncStream<Bool> { AsyncStream { $0.finish() } }

    func translate(_ request: TranslationRequest) -> AsyncThrowingStream<TranslationUpdate, Error> {
        AsyncThrowingStream { continuation in
            continuation.yield(.completed(translation: "Hello.", language: "es"))
            continuation.finish()
        }
    }
}
