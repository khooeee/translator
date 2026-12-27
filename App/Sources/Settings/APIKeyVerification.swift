import Foundation

/// What Inworld says about an API key.
enum APIKeyVerification {
    case accepted
    case rejected
    /// Inworld couldn't be reached, or didn't say.
    case unverified

    /// Lists one model with the key: free, and fails with 401 for a bad key.
    static func check(key: String, baseURL: URL) async -> APIKeyVerification {
        var components = URLComponents(url: baseURL.appendingPathComponent("llm/v1alpha/models"), resolvingAgainstBaseURL: false)
        components?.queryItems = [
            URLQueryItem(name: "provider", value: "google-ai-studio"),
            URLQueryItem(name: "model", value: "gemini-3.5-flash-lite"),
        ]
        guard let url = components?.url else { return .unverified }
        var request = URLRequest(url: url, timeoutInterval: 10)
        request.setValue("Basic \(key)", forHTTPHeaderField: "Authorization")
        guard let (_, response) = try? await URLSession.shared.data(for: request),
              let status = (response as? HTTPURLResponse)?.statusCode
        else { return .unverified }
        return switch status {
        case 200: .accepted
        case 401, 403: .rejected
        default: .unverified
        }
    }
}
