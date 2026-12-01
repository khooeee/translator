import Foundation

/// Debounces live caption updates, and writes immediately when the app leaves or returns.
@MainActor
final class ConversationAutosaveCoordinator {
    private let store: ConversationAutosave
    private let delay: Duration
    private var task: Task<Void, Never>?
    private var generation = 0
    /// When the scene last resigned. Nil while the app is in the foreground.
    private var leftAt: Date?

    init(store: ConversationAutosave = .live(), delay: Duration = .milliseconds(500)) {
        self.store = store
        self.delay = delay
    }

    func restore(now: Date = .now) -> ConversationAutosave.Saved? {
        store.load(now: now, maxPhrases: TranslationViewModel.maxPhrases)
    }

    func schedule(_ snapshot: ConversationAutosave.Snapshot) {
        generation += 1
        let generation = generation
        let delay = delay
        task?.cancel()
        task = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard let self, !Task.isCancelled, generation == self.generation else { return }
            self.store.write(snapshot, leftAt: self.leftAt)
        }
    }

    func persist(_ snapshot: ConversationAutosave.Snapshot) {
        generation += 1
        task?.cancel()
        store.write(snapshot, leftAt: leftAt)
    }

    func leave(_ snapshot: ConversationAutosave.Snapshot, at date: Date = .now) {
        leftAt = date
        persist(snapshot)
    }

    func enter(_ snapshot: ConversationAutosave.Snapshot) {
        leftAt = nil
        persist(snapshot)
    }

    func discard() {
        generation += 1
        task?.cancel()
        leftAt = nil
        store.remove()
    }

    deinit {
        task?.cancel()
    }
}
