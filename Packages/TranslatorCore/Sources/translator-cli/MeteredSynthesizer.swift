import Foundation
import Synchronization
import TranslatorCore

/// Passes speech through and records how much was asked for and how long the
/// audio took to start.
final class MeteredSynthesizer: SpeechSynthesizing {
    struct Usage {
        var requests = 0
        var failures = 0
        var characters = 0
        /// Seconds from each request to its first audio.
        var firstAudio: [Double] = []
    }

    private let inner: any SpeechSynthesizing
    private let totals = Mutex(Usage())

    init(_ inner: any SpeechSynthesizing) {
        self.inner = inner
    }

    var usage: Usage { totals.withLock { $0 } }

    func synthesize(_ text: String, language: TargetLanguage) -> AsyncThrowingStream<SpeechChunk, Error> {
        let upstream = inner.synthesize(text, language: language)
        let requestedAt = Date()
        totals.withLock {
            $0.requests += 1
            $0.characters += text.count
        }
        return .producing { [self] yield in
            do {
                var started = false
                for try await chunk in upstream {
                    if !started, !chunk.pcm.isEmpty {
                        started = true
                        totals.withLock { $0.firstAudio.append(Date().timeIntervalSince(requestedAt)) }
                    }
                    yield(chunk)
                }
            } catch {
                if !(error is CancellationError) {
                    totals.withLock { $0.failures += 1 }
                }
                throw error
            }
        }
    }
}
