import Foundation

/// Arithmetic for mono signed 16-bit little-endian PCM.
public enum PCM16 {
    public static let bytesPerSample = 2

    public static func seconds(ofBytes count: Int, sampleRate: Int) -> Double {
        Double(count) / Double(sampleRate * bytesPerSample)
    }

    public static func bytes(for duration: Duration, sampleRate: Int) -> Int {
        Int((duration.timeInterval * Double(sampleRate)).rounded()) * bytesPerSample
    }

    /// Loudness on a 0 to 1 scale, for the level meter.
    public static func level(of pcm: Data) -> Float {
        pcm.withUnsafeBytes { raw in
            let samples = raw.bindMemory(to: Int16.self)
            guard !samples.isEmpty else { return 0 }
            let sum = samples.reduce(0.0) { $0 + Double($1) * Double($1) }
            let rms = (sum / Double(samples.count)).squareRoot() / Double(Int16.max)
            return Float(min(1, rms * 4))
        }
    }
}
