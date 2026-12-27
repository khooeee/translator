import TranslatorCore

/// Narrows the voice catalog beyond the search field. Each filter accepts
/// one value or nil for all voices.
struct VoiceFilter {
    /// `gender` and `ageGroup` values as returned by the voices API. The API
    /// reports an empty string for voices with no value; that is "unspecified".
    static let unspecified = ""

    var languageCode: String?
    var gender: String?
    var ageGroup: String?

    var isActive: Bool {
        languageCode != nil || gender != nil || ageGroup != nil
    }

    mutating func clear() {
        self = VoiceFilter()
    }

    func matches(_ voice: InworldClient.Voice) -> Bool {
        if let languageCode, voice.languageCode != languageCode { return false }
        if let gender, voice.gender?.nonEmpty ?? Self.unspecified != gender { return false }
        if let ageGroup, voice.ageGroup?.nonEmpty ?? Self.unspecified != ageGroup { return false }
        return true
    }
}
