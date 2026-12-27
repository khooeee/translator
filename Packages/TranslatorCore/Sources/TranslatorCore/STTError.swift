/// An error frame from the STT service, in gRPC status form.
public struct STTServiceError: Error, Sendable, Equatable {
    public let code: Int
    public let message: String

    public init(code: Int, message: String) {
        self.code = code
        self.message = message
    }

    /// The request itself is wrong; retrying the same request cannot help.
    public var isInvalidArgument: Bool { code == 3 }
    /// The live service answers a wrong key with 7 (PERMISSION_DENIED) and a
    /// missing one with 16 (UNAUTHENTICATED).
    public var isAuthentication: Bool { code == 7 || code == 16 }
}

public enum STTConnectionError: Error, Sendable, Equatable {
    case connectFailed
    case disconnected
}
