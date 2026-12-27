import Foundation

/// What is needed to open one STT connection.
public struct STTCredential: Sendable, Equatable {
    /// The value of the `Authorization` header.
    public let authorization: String
    public let websocketURL: URL
    public let modelID: String

    public init(authorization: String, websocketURL: URL, modelID: String) {
        self.authorization = authorization
        self.websocketURL = websocketURL
        self.modelID = modelID
    }
}

public protocol CredentialProviding: Sendable {
    /// Called before every connection attempt, including reconnects, so a
    /// changed API key takes effect on the next connection.
    func sttCredential() async throws -> STTCredential
}
