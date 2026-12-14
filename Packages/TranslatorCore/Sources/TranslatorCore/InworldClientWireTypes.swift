import Foundation

extension InworldClient {
    // MARK: Wire types

    struct VoicePage: Decodable {
        let voices: [Voice]?
        let nextPageToken: String?
    }

    struct VoicePreview: Decodable {
        let audioContent: Data
    }

    struct ModelPage: Decodable {
        struct Entry: Decodable {
            /// The value to send as `model` in a request.
            let id: String
            /// The model's name at its provider.
            let model: String
            let provider: String
            /// Omitted when false.
            let isSupported: Bool?
            let endpoints: [String]?
            let pricing: Pricing?
            let spec: Spec?
        }

        struct Spec: Decodable {
            struct Capabilities: Decodable {
                struct Reasoning: Decodable {
                    let supported: Bool?
                    let supportedLevels: [String]?
                }

                let reasoning: Bool?
                let reasoningCapability: Reasoning?
            }

            let capabilities: Capabilities?
        }

        /// USD per token, as listed by Inworld.
        struct Pricing: Decodable {
            let promptToken: Double?
            let completionToken: Double?
        }

        let models: [Entry]
    }

    struct ChatRequest: Encodable {
        let model: String
        let models: [String]?
        let messages: [TranslationPrompt.Message]
        let stream: Bool
        let temperature: Double?
        let maxTokens: Int?
        let reasoningEffort: String?

        enum CodingKeys: String, CodingKey {
            case model, models, messages, stream, temperature
            case maxTokens = "max_tokens"
            case reasoningEffort = "reasoning_effort"
        }
    }

    struct ChatChunk: Decodable {
        struct Choice: Decodable {
            struct Delta: Decodable {
                let content: String?
            }

            let delta: Delta?
        }

        struct Usage: Decodable {
            let promptTokens: Int?
            let completionTokens: Int?

            enum CodingKeys: String, CodingKey {
                case promptTokens = "prompt_tokens"
                case completionTokens = "completion_tokens"
            }
        }

        struct ErrorPayload: Decodable {
            let message: String?
        }

        let model: String?
        let choices: [Choice]?
        let usage: Usage?
        let error: ErrorPayload?
    }

    struct SpeechRequest: Encodable {
        struct AudioConfig: Encodable {
            let audioEncoding: String
            let sampleRateHertz: Int
            let speakingRate: Double
        }

        let text: String
        let voiceId: String
        let modelId: String
        let language: String
        let timestampType: String
        let timestampTransportStrategy: String
        let audioConfig: AudioConfig
    }

    struct SpeechResponse: Decodable {
        struct Result: Decodable {
            private struct TimestampInfo: Decodable {
                let wordAlignment: InworldSpeechAlignment.Tokens?
            }

            let audioContent: String?
            let alignment: InworldSpeechAlignment.Tokens?

            private enum CodingKeys: String, CodingKey {
                case audioContent, timestampInfo
            }

            init(from decoder: any Decoder) throws {
                let container = try decoder.container(keyedBy: CodingKeys.self)
                audioContent = try container.decodeIfPresent(String.self, forKey: .audioContent)
                // Optional alignment should never make an audio chunk unplayable.
                alignment = (try? container.decode(TimestampInfo.self, forKey: .timestampInfo))?.wordAlignment
            }
        }

        struct ErrorPayload: Decodable {
            let code: Int?
            let message: String?
        }

        let result: Result?
        let error: ErrorPayload?
    }
}
