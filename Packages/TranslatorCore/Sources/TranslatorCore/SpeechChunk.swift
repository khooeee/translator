import Foundation

/// A piece of synthesized PCM and any word alignment delivered with it.
public struct SpeechChunk: Sendable, Equatable {
    public struct Word: Sendable, Equatable {
        /// UTF-16 range in the original text passed to the synthesizer.
        public let range: NSRange
        /// Seconds from the beginning of the synthesized audio.
        public let start: TimeInterval
        public let end: TimeInterval

        public init(range: NSRange, start: TimeInterval, end: TimeInterval) {
            self.range = range
            self.start = start
            self.end = end
        }
    }

    public let pcm: Data
    public let words: [Word]

    public init(pcm: Data, words: [Word] = []) {
        self.pcm = pcm
        self.words = words
    }
}
