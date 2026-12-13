import TranslatorCore

/// Narrows the voice catalog beyond the search field. Each dimension is
/// single-select; nil means "all".
struct VoiceFilter {
    enum Source {
        case system
        case custom
    }

    /// `gender` and `ageGroup` values as returned by the voices API. The API
    /// reports an empty string for voices with no value; that is "unspecified".
    static let unspecified = ""

    var languageCode: String?
    var gender: String?
    var ageGroup: String?
    var source: Source?

    var isActive: Bool {
        languageCode != nil || gender != nil || ageGroup != nil || source != nil
    }

    mutating func clear() {
        self = VoiceFilter()
    }

    func matches(_ voice: InworldClient.Voice) -> Bool {
        if let languageCode, voice.languageCode != languageCode { return false }
        if let gender, Self.value(voice.gender) != gender { return false }
        if let ageGroup, Self.value(voice.ageGroup) != ageGroup { return false }
        if let source {
            let isSystem = voice.source?.uppercased() == "SYSTEM"
            if (source == .system) != isSystem { return false }
        }
        return true
    }

    private static func value(_ raw: String?) -> String {
        raw.flatMap { $0.isEmpty ? nil : $0 } ?? unspecified
    }
}
