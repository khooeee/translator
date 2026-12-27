extension Array<Double> {
    /// The value `p` of the way through the sorted array, from 0 to 1.
    func percentile(_ p: Double) -> Double? {
        guard !isEmpty else { return nil }
        return sorted()[Swift.min(count - 1, Int((Double(count - 1) * p).rounded()))]
    }
}
