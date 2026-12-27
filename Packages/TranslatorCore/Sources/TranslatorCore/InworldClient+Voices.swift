import Foundation

extension InworldClient {
    public struct Voice: Decodable, Identifiable, Sendable {
        private let voiceId: String
        private let displayName: String?
        public let languageCode: String?
        public let gender: String?
        public let ageGroup: String?

        public var id: String { voiceId }
        public var name: String { displayName?.nonEmpty ?? voiceId }
    }

    public func listVoices() async throws -> [Voice] {
        var voices: [Voice.ID: Voice] = [:]
        var nextPage: String?
        var seenPageTokens: Set<String> = []
        repeat {
            try Task.checkCancellation()
            var query = [URLQueryItem(name: "pageSize", value: "100")]
            if let nextPage { query.append(URLQueryItem(name: "pageToken", value: nextPage)) }
            let data = try await get("/voices/v1/voices", query: query)
            let page = try JSONDecoder().decode(VoicePage.self, from: data)
            for voice in page.voices ?? [] { voices[voice.id] = voice }
            nextPage = page.nextPageToken?.nonEmpty
            if let nextPage, !seenPageTokens.insert(nextPage).inserted { throw ServiceError.invalidResponse }
        } while nextPage != nil
        return voices.values.sorted {
            let order = $0.name.localizedStandardCompare($1.name)
            return order == .orderedSame ? $0.id < $1.id : order == .orderedAscending
        }
    }

    public func voicePreview(id: Voice.ID) async throws -> Data {
        let data = try await get("/tts/v1/voice:preview", query: [
            URLQueryItem(name: "voice_id", value: id),
            URLQueryItem(name: "model_id", value: configuration.ttsModel),
        ])
        let preview = try JSONDecoder().decode(VoicePreview.self, from: data)
        guard !preview.audioContent.isEmpty else { throw ServiceError.invalidResponse }
        return preview.audioContent
    }
}
