import TranslatorCore

/// Narrows the voice catalog beyond the search field. Language, gender, and
/// age are single-select; nil means "all". Tags are multi-select: a voice
/// must carry every selected tag to match.
struct VoiceFilter {
    /// `gender` and `ageGroup` values as returned by the voices API. The API
    /// reports an empty string for voices with no value; that is "unspecified".
    static let unspecified = ""

    var languageCode: String?
    var gender: String?
    var ageGroup: String?
    /// A voice may carry several tags; these match voices that have all of them.
    var tags: Set<String> = []

    var isActive: Bool {
        languageCode != nil || gender != nil || ageGroup != nil || !tags.isEmpty
    }

    mutating func clear() {
        self = VoiceFilter()
    }

    func matches(_ voice: InworldClient.Voice) -> Bool {
        if let languageCode, voice.languageCode != languageCode { return false }
        if let gender, Self.value(voice.gender) != gender { return false }
        if let ageGroup, Self.value(voice.ageGroup) != ageGroup { return false }
        let voiceTags = Set(voice.tags ?? [])
        if !tags.isSubset(of: voiceTags) { return false }
        return true
    }

    private static func value(_ raw: String?) -> String {
        raw.flatMap { $0.isEmpty ? nil : $0 } ?? unspecified
    }
}
