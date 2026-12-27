import TranslatorCore

/// Promises the pipeline makes about its phrases, and how often a run broke them.
struct Integrity {
    let outOfOrder: Int
    let changedAfterSettling: Int
    let reopened: Int
    let unsettled: Int
    let spokenOutOfOrder: Int

    var problems: Int { outOfOrder + changedAfterSettling + reopened + unsettled + spokenOutOfOrder }

    init(collector: Collector) {
        let spoken = collector.speechStarts.map(\.id)
        outOfOrder = collector.outOfOrder
        changedAfterSettling = collector.changedAfterSettling
        reopened = collector.reopened
        unsettled = collector.phrases.values.count { !$0.isSettled }
        spokenOutOfOrder = zip(spoken, spoken.dropFirst()).count { $0 >= $1 }
    }
}
