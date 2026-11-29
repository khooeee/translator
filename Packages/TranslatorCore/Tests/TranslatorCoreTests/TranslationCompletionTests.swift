import Foundation
import Testing
import TranslatorCore

struct TranslationCompletionTests {
    @Test func retriesATruncatedTranslationWithMoreTokens() async {
        let updates = await translate("Regresaremos mañana.")

        #expect(updates == [
            .pending, .language("es"), .partial("We will"),
            .pending, .language("es"), .partial("We will return tomorrow."),
            .completed("We will return tomorrow.", language: "es"),
        ])
    }

    @Test func neverCompletesAPersistentlyTruncatedTranslation() async {
        let updates = await translate("Seguiremos hasta el final.")

        #expect(updates == [
            .pending, .language("es"), .partial("We will"),
            .pending, .language("es"), .partial("We will"),
            .unavailable(.failed, error: .invalidResponse),
        ])
    }

    @Test func completesATranslationOfAnUnfinishedSourcePhrase() async {
        let updates = await translate("Si él viene")

        #expect(updates.last == .completed("If he comes", language: "es"))
        #expect(updates.filter { $0 == .pending }.count == 1)
    }

    private func translate(_ phrase: String) async -> [TranslationPipeline.Update.Kind] {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [CompletionFixtureProtocol.self]
        let client = InworldClient(session: URLSession(configuration: configuration), apiKey: { "test" })
        let pipeline = TranslationPipeline(translator: client)
        await pipeline.submit(id: PhraseID(1), text: phrase)
        var updates: [TranslationPipeline.Update.Kind] = []
        for await update in pipeline.updates {
            updates.append(update.kind)
            switch update.kind {
            case .completed, .unavailable: return updates
            default: break
            }
        }
        return updates
    }
}

private final class CompletionFixtureProtocol: URLProtocol, @unchecked Sendable {
    private struct Request: Decodable {
        struct Message: Decodable { let content: String }
        let messages: [Message]
        let max_tokens: Int
    }

    private struct Input: Decodable { let phrase: String }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        do {
            let decoder = JSONDecoder()
            let body = try decoder.decode(Request.self, from: requestBody())
            let message = try #require(body.messages.last)
            let phrase = try decoder.decode(Input.self, from: Data(message.content.utf8)).phrase
            let (text, reason) = switch phrase {
            case "Regresaremos mañana." where body.max_tokens >= 512: ("We will return tomorrow.", "stop")
            case "Regresaremos mañana.", "Seguiremos hasta el final.": ("We will", "length")
            case "Si él viene": ("If he comes", "stop")
            default: throw URLError(.badURL)
            }
            let url = try #require(request.url)
            let response = try #require(HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil))
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            let stream = """
            data: {"choices":[{"delta":{"content":"es\\n\(text)"},"finish_reason":null}]}

            data: {"choices":[{"delta":{},"finish_reason":"\(reason)"}]}

            data: {"choices":[{"delta":{},"finish_reason":null}],"usage":{"prompt_tokens":5,"completion_tokens":3}}

            data: [DONE]

            """
            client?.urlProtocol(self, didLoad: Data(stream.utf8))
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    private func requestBody() throws -> Data {
        if let body = request.httpBody { return body }
        let stream = try #require(request.httpBodyStream)
        stream.open()
        defer { stream.close() }
        var body = Data()
        var buffer = [UInt8](repeating: 0, count: 1024)
        while true {
            let count = stream.read(&buffer, maxLength: buffer.count)
            guard count >= 0 else { throw URLError(.cannotDecodeRawData) }
            guard count > 0 else { return body }
            body.append(contentsOf: buffer.prefix(count))
        }
    }
}
