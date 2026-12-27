import Foundation

/// This process's memory over a run, sampled at most every 30 seconds.
struct MemoryLog {
    private let startedAt: Date
    private(set) var samples: [(seconds: Double, megabytes: Double)] = [(0, residentMegabytes())]

    init(startedAt: Date) {
        self.startedAt = startedAt
    }

    mutating func sampleIfDue() {
        if let last = samples.last, Date().timeIntervalSince(startedAt) - last.seconds < 30 { return }
        sample()
    }

    mutating func sample() {
        samples.append((Date().timeIntervalSince(startedAt), residentMegabytes()))
    }
}
