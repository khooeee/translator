import Foundation
import TranslatorCore

/// Follows a session's events: prints them, keeps the phrases, and checks
/// their order and stability as they arrive.
final class Collector: @unchecked Sendable {
    // Written only from the single task that consumes the session's events.
    private(set) var phrases: [PhraseID: Phrase] = [:]
    private(set) var statuses: [SessionStatus] = []
    private(set) var notices: [SessionNotice] = []
    /// The phrase being spoken now.
    private(set) var speaking: PhraseID?
    /// When each phrase started to be spoken, in order.
    private(set) var speechStarts: [(id: PhraseID, at: Date)] = []

    private(set) var outOfOrder = 0
    private(set) var changedAfterSettling = 0
    private(set) var reopened = 0
    private var newestID: PhraseID?
    private var printed: Set<PhraseID> = []

    func handle(_ event: SessionEvent) {
        switch event {
        case .status(let status):
            statuses.append(status)
            if status != .listening { print("  · status: \(status)") }
        case .notice(let notice):
            notices.append(notice)
            print("  ! notice: \(notice)")
        case .phrase(let phrase):
            check(phrase)
            phrases[phrase.id] = phrase
            if phrase.isSettled, printed.insert(phrase.id).inserted { printSettled(phrase) }
        case .removed(let id):
            phrases[id] = nil
        case .speaking(let id):
            speaking = id
            if let id {
                speechStarts.append((id, Date()))
                print("  🔈 speaking \(id)")
            }
        case .level, .speechQueueDepth, .spokenWord:
            break
        }
    }

    private func check(_ phrase: Phrase) {
        guard let previous = phrases[phrase.id] else {
            if let newestID, phrase.id < newestID { outOfOrder += 1 }
            newestID = phrase.id
            return
        }
        if previous.isSettled, (previous.sourceText, previous.translation) != (phrase.sourceText, phrase.translation) {
            changedAfterSettling += 1
        }
        if previous.sourceState != .provisional, phrase.sourceState == .provisional {
            reopened += 1
        }
    }

    private func printSettled(_ phrase: Phrase) {
        let latency = phrase.timing.translationLatency.map { String(format: "%4.0f ms", $0 * 1000) } ?? "      –"
        let english = switch phrase.translation {
        case .completed(let text): text
        case .unavailable(let reason): "(\(reason))"
        default: ""
        }
        print("\(phrase.id) [\(phrase.languageCode ?? "??")] \(latency)  \(phrase.sourceText)\n         → \(english)")
    }
}
