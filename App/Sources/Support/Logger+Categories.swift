import os

extension Logger {
    private static let subsystem = "InworldTranslator"

    /// Capture, playback, and routing.
    static let audio = Logger(subsystem: subsystem, category: "audio")
    static let liveCaptions = Logger(subsystem: subsystem, category: "live-captions")
}
