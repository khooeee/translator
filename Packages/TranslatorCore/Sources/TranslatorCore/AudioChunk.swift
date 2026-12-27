import Foundation

/// 16 kHz mono signed 16-bit little-endian PCM, with its loudness.
public struct AudioChunk: Sendable, Equatable {
    public static let sampleRate = 16_000

    public let pcm: Data
    /// Loudness of this chunk, 0 through 1.
    public let level: Float

    public init(pcm: Data, level: Float) {
        self.pcm = pcm
        self.level = level
    }

    /// Measures the chunk's loudness for the level meter.
    public init(pcm: Data) {
        self.init(pcm: pcm, level: PCM16.level(of: pcm))
    }
}
