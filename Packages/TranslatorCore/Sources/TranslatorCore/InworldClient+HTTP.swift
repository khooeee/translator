import Foundation

extension InworldClient {
    // MARK: HTTP

    /// Sends `body` as a JSON POST and returns the streamed reply once the
    /// status says the request was accepted.
    func post(_ body: some Encodable, to url: URL, accept: String? = nil) async throws -> URLSession.AsyncBytes {
        let request = try await postRequest(body, to: url, accept: accept)
        let (bytes, response) = try await session.bytes(for: request)
        // Failures before the first chunk arrive as a normal HTTP error.
        try Self.requireOK(response)
        return bytes
    }

    func postRequest(_ body: some Encodable, to url: URL, accept: String?) async throws -> URLRequest {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        request.httpMethod = "POST"
        request.setValue(try await authorization(), forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let accept { request.setValue(accept, forHTTPHeaderField: "Accept") }
        request.httpBody = try JSONEncoder().encode(body)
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
