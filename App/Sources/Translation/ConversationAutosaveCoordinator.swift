import Foundation

/// Debounces live caption updates and flushes the snapshot when the app leaves the foreground.
@MainActor
final class ConversationAutosaveCoordinator {
    private let store: ConversationAutosave
    private let delay: Duration
    private var task: Task<Void, Never>?
    private var generation = 0

    init(store: ConversationAutosave = .live(), delay: Duration = .milliseconds(500)) {
        self.store = store
        self.delay = delay
    }

    func restore() -> ConversationAutosave.Saved? {
        store.load(maxPhrases: TranslationViewModel.maxPhrases)
    }

    func schedule(_ snapshot: ConversationAutosave.Snapshot) {
        generation += 1
        let generation = generation
        let delay = delay
        task?.cancel()
        task = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard let self, !Task.isCancelled, generation == self.generation else { return }
            self.store.write(snapshot)
        }
    }

    func persist(_ snapshot: ConversationAutosave.Snapshot) {
        generation += 1
        task?.cancel()
        store.write(snapshot)
    }

    func discard() {
        generation += 1
        task?.cancel()
        store.remove()
    }

    deinit {
        task?.cancel()
    }
}
