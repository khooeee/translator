import Foundation

/// Measured times in seconds, summed up by median and 95th percentile.
struct Durations: CustomStringConvertible {
    let seconds: [Double]

    var p50: Double? { seconds.percentile(0.5) }
    var p95: Double? { seconds.percentile(0.95) }

    var description: String {
        "p50 \(Self.milliseconds(p50)), p95 \(Self.milliseconds(p95))"
    }

    static func milliseconds(_ seconds: Double?) -> String {
        seconds.map { String(format: "%.0f ms", $0 * 1000) } ?? "–"
    }
}
