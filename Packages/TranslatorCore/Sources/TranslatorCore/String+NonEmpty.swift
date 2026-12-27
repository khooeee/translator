extension String {
    /// The string, or nil when it is empty.
    public var nonEmpty: String? { isEmpty ? nil : self }
}
