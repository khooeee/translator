import Foundation

extension InworldClient {
    // MARK: Voices

    public func listVoices() async throws -> [Voice] {
        var voices: [Voice.ID: Voice] = [:]
        var nextPage: String?
        var seenPageTokens: Set<String> = []
        let authorization = try await authorization()
        repeat {
            try Task.checkCancellation()
            var query = [URLQueryItem(name: "pageSize", value: "100")]
            if let nextPage { query.append(URLQueryItem(name: "pageToken", value: nextPage)) }
            let data = try await getData(path: "/voices/v1/voices", query: query, authorization: authorization)
            let page = try JSONDecoder().decode(VoicePage.self, from: data)
            for voice in page.voices ?? [] { voices[voice.id] = voice }
            nextPage = page.nextPageToken.flatMap { $0.isEmpty ? nil : $0 }
            if let nextPage, !seenPageTokens.insert(nextPage).inserted { throw ServiceError.invalidResponse }
        } while nextPage != nil
        let catalog = voices.values.sorted {
            let order = $0.name.localizedStandardCompare($1.name)
            return order == .orderedSame ? $0.id < $1.id : order == .orderedAscending
        }
        return await mergingLegacyTags(catalog, authorization: authorization)
    }

    /// The Voice API leaves most system-voice tags empty, but the deprecated
    /// TTS voice list still describes them (`energetic`, `warm`, …). Tags are
    /// merged in by voice ID; if that endpoint fails the catalog still loads,
    /// just with fewer tag filters.
    private func mergingLegacyTags(_ voices: [Voice], authorization: String) async -> [Voice] {
        struct LegacyPage: Decodable {
            struct Entry: Decodable {
                let voiceId: String
                let tags: [String]?
            }
            let voices: [Entry]?
        }
        guard let data = try? await getData(path: "/tts/v1/voices", query: [], authorization: authorization),
              let page = try? JSONDecoder().decode(LegacyPage.self, from: data) else { return voices }
        var tagsByID: [String: [String]] = [:]
        for entry in page.voices ?? [] {
            if let tags = entry.tags, !tags.isEmpty { tagsByID[entry.voiceId] = tags }
        }
        guard !tagsByID.isEmpty else { return voices }
        return voices.map { voice in
            guard let extra = tagsByID[voice.id] else { return voice }
            var merged = voice
            merged.tags = Array(Set((voice.tags ?? []) + extra)).sorted()
            return merged
        }
    }

    public func voicePreview(id: Voice.ID) async throws -> Data {
        let authorization = try await authorization()
        let data = try await getData(path: "/tts/v1/voice:preview", query: [
            URLQueryItem(name: "voice_id", value: id),
            URLQueryItem(name: "model_id", value: configuration.ttsModel),
        ], authorization: authorization)
        let preview = try JSONDecoder().decode(VoicePreview.self, from: data)
        guard !preview.audioContent.isEmpty else { throw ServiceError.invalidResponse }
        return preview.audioContent
    }

    func getData(path: String, query: [URLQueryItem], authorization: String) async throws -> Data {
        guard let url = configuration.url(path: path, query: query) else { throw ServiceError.invalidResponse }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        request.setValue(authorization, forHTTPHeaderField: "Authorization")
        let (data, response) = try await session.data(for: request)
        try Self.requireOK(response)
        return data
    }
}
