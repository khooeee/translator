import ActivityKit

/// Status and language names arrive in the app's selected interface language.
struct LiveCaptionAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable, Sendable {
        var caption: String?
        var original: String?
        var languages: String
        var status: String
        var statusSymbol: String
        var isRightToLeft: Bool

        /// The theme's dark colors as 0xRRGGBB, as in Picture in Picture.
        var background: UInt32
        var accent: UInt32
        var secondaryText: UInt32
    }
}
