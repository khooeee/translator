import Foundation

extension InworldClient {
    /// Sends `body` as a JSON POST and returns the streamed reply once the
    /// status says the request was accepted.
    func post(_ body: some Encodable, to url: URL, accept: String? = nil) async throws -> URLSession.AsyncBytes {
        var request = try await request(to: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let accept { request.setValue(accept, forHTTPHeaderField: "Accept") }
        request.httpBody = try JSONEncoder().encode(body)
        let (bytes, response) = try await session.bytes(for: request)
        // Failures before the first chunk arrive as a normal HTTP error.
        try Self.requireOK(response)
        return bytes
    }

    /// Returns the whole reply to a GET, once the status says the request was accepted.
    func get(_ path: String, query: [URLQueryItem]) async throws -> Data {
        guard let url = configuration.url(path: path, query: query) else { throw ServiceError.invalidResponse }
        let (data, response) = try await session.data(for: request(to: url))
        try Self.requireOK(response)
        return data
    }

    /// A request signed with the current key, never answered from the cache.
    private func request(to url: URL) async throws -> URLRequest {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        request.setValue(try await authorization(), forHTTPHeaderField: "Authorization")
        return request
    }

    /// Throws the matching service error for anything but HTTP 200.
    static func requireOK(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else { throw ServiceError.invalidResponse }
        guard http.statusCode == 200 else { throw error(for: http) }
    }

    static func error(for response: HTTPURLResponse) -> ServiceError {
        switch response.statusCode {
        case 401, 403:
            return .unauthorized
        case 402:
            return .quotaExceeded
        case 429:
            return .rateLimited(retryAfter: response.value(forHTTPHeaderField: "Retry-After").flatMap(TimeInterval.init))
        default:
            return .server(status: response.statusCode)
        }
    }

    /// Maps an in-band error's gRPC status code.
    static func error(forStatusCode code: Int?) -> ServiceError {
        switch code {
        case 7, 16: .unauthorized // PERMISSION_DENIED, UNAUTHENTICATED
        case 8: .rateLimited(retryAfter: nil) // RESOURCE_EXHAUSTED
        default: .server(status: 502)
        }
    }

    static func normalize(_ error: Error) -> Error {
        if error is ServiceError || error is CancellationError { return error }
        if let urlError = error as? URLError, urlError.code == .cancelled { return CancellationError() }
        return ServiceError.transport
    }
}
