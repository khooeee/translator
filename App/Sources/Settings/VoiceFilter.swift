import TranslatorCore

/// Narrows the voice catalog beyond the search field. Each dimension is
/// single-select; nil means "all".
struct VoiceFilter {
    /// `gender` and `ageGroup` values as returned by the voices API. The API
    /// reports an empty string for voices with no value; that is "unspecified".
    static let unspecified = ""

    var languageCode: String?
    var gender: String?
    var ageGroup: String?
    /// A voice may carry several tags; this matches voices that have it.
    var tag: String?

    var isActive: Bool {
        languageCode != nil || gender != nil || ageGroup != nil || tag != nil
    }

    mutating func clear() {
        self = VoiceFilter()
    }

    func matches(_ voice: InworldClient.Voice) -> Bool {
        if let languageCode, voice.languageCode != languageCode { return false }
        if let gender, Self.value(voice.gender) != gender { return false }
        if let ageGroup, Self.value(voice.ageGroup) != ageGroup { return false }
        if let tag, !(voice.tags ?? []).contains(tag) { return false }
        return true
    }

    private static func value(_ raw: String?) -> String {
        raw.flatMap { $0.isEmpty ? nil : $0 } ?? unspecified
    }
}
