import Foundation
import TranslatorCore

/// How the Open screen orders saved conversations.
enum ConversationSort: String, CaseIterable, Sendable {
    case newestFirst
    case oldestFirst
    case nameAscending
    case nameDescending
    case mostCaptions
    case fewestCaptions
    case conversationFirst
    case speechFirst

    /// The menu section this option sits under.
    enum Group: CaseIterable {
        case date
        case name
        case captions
        case mode

        var title: String {
            switch self {
            case .date: String(localized: "Date Saved")
            case .name: String(localized: "Name")
            case .captions: String(localized: "Captions")
            case .mode: String(localized: "Mode")
            }
        }

        var options: [ConversationSort] {
            switch self {
            case .date: [.newestFirst, .oldestFirst]
            case .name: [.nameAscending, .nameDescending]
            case .captions: [.mostCaptions, .fewestCaptions]
            case .mode: [.conversationFirst, .speechFirst]
            }
        }
    }

    var title: String {
        switch self {
        case .newestFirst: String(localized: "Newest First")
        case .oldestFirst: String(localized: "Oldest First")
        case .nameAscending: String(localized: "A–Z")
        case .nameDescending: String(localized: "Z–A")
        case .mostCaptions: String(localized: "Most")
        case .fewestCaptions: String(localized: "Fewest")
        case .conversationFirst: String(localized: "Conversation First")
        case .speechFirst: String(localized: "Speech First")
        }
    }

    func ordered(_ entries: [ConversationLibrary.Entry]) -> [ConversationLibrary.Entry] {
        entries.sorted(by: self.precedes)
    }

    /// True when `lhs` belongs above `rhs`.
    private func precedes(_ lhs: ConversationLibrary.Entry, _ rhs: ConversationLibrary.Entry) -> Bool {
        switch self {
        case .newestFirst, .oldestFirst:
            if lhs.savedAt != rhs.savedAt {
                return self == .newestFirst ? lhs.savedAt > rhs.savedAt : lhs.savedAt < rhs.savedAt
            }
            return byName(lhs, rhs)
        case .nameAscending, .nameDescending:
            let order = lhs.title.localizedStandardCompare(rhs.title)
            if order != .orderedSame {
                return self == .nameAscending ? order == .orderedAscending : order == .orderedDescending
            }
            return byRecency(lhs, rhs)
        case .mostCaptions, .fewestCaptions:
            if lhs.captionCount != rhs.captionCount {
                return self == .mostCaptions ? lhs.captionCount > rhs.captionCount : lhs.captionCount < rhs.captionCount
            }
            return byRecency(lhs, rhs)
        case .conversationFirst, .speechFirst:
            let lhsRank = Self.modeRank(lhs.mode)
            let rhsRank = Self.modeRank(rhs.mode)
            if lhsRank != rhsRank {
                return self == .conversationFirst ? lhsRank < rhsRank : lhsRank > rhsRank
            }
            return byRecency(lhs, rhs)
        }
    }

    /// Newest first, then by name, then by file name. Deterministic on ties.
    private func byRecency(_ lhs: ConversationLibrary.Entry, _ rhs: ConversationLibrary.Entry) -> Bool {
        lhs.savedAt != rhs.savedAt ? lhs.savedAt > rhs.savedAt : byName(lhs, rhs)
    }

    private func byName(_ lhs: ConversationLibrary.Entry, _ rhs: ConversationLibrary.Entry) -> Bool {
        let order = lhs.title.localizedStandardCompare(rhs.title)
        return order == .orderedAscending
            || (order == .orderedSame && lhs.url.lastPathComponent < rhs.url.lastPathComponent)
    }

    private static func modeRank(_ mode: ListeningMode?) -> Int {
        switch mode {
        case .conversation: 0
        case .speech: 1
        case nil: 2
        }
    }
}
