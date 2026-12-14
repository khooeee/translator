import Foundation

extension InworldClient {
    // MARK: Models

    /// A chat model the account can call through `/v1/chat/completions`.
    public struct Model: Identifiable, Sendable {
        /// The value to send as `model` in a chat completion, such as
        /// `google-ai-studio/gemini-2.5-flash`.
        public let id: String
        /// The model's name at its provider.
        public let name: String
        public let provider: String
        /// USD per million input tokens, when the catalog lists a price.
        public let inputPricePerMillion: Double?
        /// USD per million output tokens, when the catalog lists a price.
        public let outputPricePerMillion: Double?
        public let reasoningEfforts: [ReasoningEffort]

        /// Whether the model is one the app recommends for live translation.
        /// Matches the catalog id, or the bare model name under any provider.
        public var isRecommended: Bool {
            InworldClient.Configuration.recommendedTranslationModels.contains {
                $0 == id || $0.hasSuffix("/\(name)")
            }
        }
    }

    /// The chat models Inworld lists for this account's key, in catalog order.
    public func listModels() async throws -> [Model] {
        let authorization = try await authorization()
        let data = try await getData(path: "/llm/v1alpha/models", query: [
            URLQueryItem(name: "endpoints", value: "/v1/chat/completions"),
        ], authorization: authorization)
        let page = try JSONDecoder().decode(ModelPage.self, from: data)
        return page.models.compactMap { entry in
            guard entry.isSupported != false,
                  entry.endpoints?.contains("/v1/chat/completions") ?? true
            else { return nil }
            return Model(
                id: entry.id,
                name: entry.model,
                provider: entry.provider,
                inputPricePerMillion: entry.pricing?.promptToken.map { $0 * 1_000_000 },
                outputPricePerMillion: entry.pricing?.completionToken.map { $0 * 1_000_000 },
                reasoningEfforts: entry.spec?.capabilities?.efforts ?? []
            )
        }
    }
}

private extension InworldClient.ModelPage.Spec.Capabilities {
    var efforts: [ReasoningEffort] {
        guard reasoning != false, let capability = reasoningCapability, capability.supported != false,
              let levels = capability.supportedLevels else { return [] }
        // List models uses EFFORT_XHIGH, while completions accept xhigh.
        let supported = Set(levels.map { String($0.lowercased().trimmingPrefix("effort_")) })
        return ReasoningEffort.allCases.filter { supported.contains($0.rawValue) }
    }
}
