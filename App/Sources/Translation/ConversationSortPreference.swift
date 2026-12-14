import Foundation

/// The Open screen's sort choice, remembered between launches.
@MainActor
struct ConversationSortPreference {
    let defaults: UserDefaults
    private static let key = "ConversationLibrarySort"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var sort: ConversationSort {
        defaults.string(forKey: Self.key).flatMap(ConversationSort.init(rawValue:)) ?? .newestFirst
    }

    func select(_ sort: ConversationSort) {
        defaults.set(sort.rawValue, forKey: Self.key)
    }
}
