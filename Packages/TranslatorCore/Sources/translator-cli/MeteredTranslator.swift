import Synchronization
import TranslatorCore

/// Passes translations through and adds up the tokens they were billed for.
final class MeteredTranslator: Translating {
    struct Usage {
        var promptTokens = 0
        var completionTokens = 0
        var requests = 0
        /// How many replies each model gave.
        var models: [String: Int] = [:]
    }

    private let inner: any Translating
    private let totals = Mutex(Usage())

    init(_ inner: any Translating) {
        self.inner = inner
    }

    var usage: Usage { totals.withLock { $0 } }

    func translate(_ request: TranslationRequest) -> AsyncThrowingStream<TranslationUpdate, Error> {
        let upstream = inner.translate(request)
        totals.withLock { $0.requests += 1 }
        return .producing { [self] yield in
            for try await update in upstream {
                if case .usage(let prompt, let completion, let model) = update {
                    totals.withLock {
                        $0.promptTokens += prompt
                        $0.completionTokens += completion
                        if let model { $0.models[model, default: 0] += 1 }
                    }
                }
                yield(update)
            }
        }
    }
}
