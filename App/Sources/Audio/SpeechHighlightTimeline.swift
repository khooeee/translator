import Foundation
import TranslatorCore

/// Places word changes on PCM frame boundaries, independent of download timing.
struct SpeechHighlightTimeline {
    struct Boundary: Sendable {
        let frame: Int
        let word: NSRange?
    }

    private var pending: [Boundary] = []
    private var lastWordEnd = 0
    private(set) var scheduledFrames = 0

    mutating func append(_ words: [SpeechChunk.Word]) {
        let rate = Double(SpeechAudio.sampleRate)
        for word in words {
            guard let start = Int(exactly: (word.start * rate).rounded()),
                  let end = Int(exactly: (word.end * rate).rounded()) else { continue }
            let begin = max(lastWordEnd, start)
            guard begin < end else { continue }
            pending.append(Boundary(frame: begin, word: word.range))
            pending.append(Boundary(frame: end, word: nil))
            lastWordEnd = end
        }
    }

    mutating func schedule(frames: Int) -> [Boundary] {
        let first = scheduledFrames + 1
        scheduledFrames += frames
        let ready = pending.prefix { $0.frame <= scheduledFrames }
        var boundaries: [Boundary] = []
        for boundary in ready {
            // For a change at the very start, use the first played sample.
            let frame = max(first, boundary.frame)
            if boundaries.last?.frame == frame { boundaries.removeLast() }
            boundaries.append(Boundary(frame: frame, word: boundary.word))
        }
        pending.removeFirst(ready.count)
        return boundaries
    }
}
