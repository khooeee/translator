import Foundation
import TranslatorCore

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

    func schedule(phrases: [Phrase], mode: ListeningMode) {
        generation += 1
        let generation = generation
        let delay = delay
        task?.cancel()
        task = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard let self, !Task.isCancelled, generation == self.generation else { return }
            self.store.write(phrases: phrases, mode: mode, leftAt: self.leftAt)
        }
    }

    func persist(phrases: [Phrase], mode: ListeningMode) {
        generation += 1
        task?.cancel()
        store.write(phrases: phrases, mode: mode, leftAt: leftAt)
    }

    func leave(phrases: [Phrase], mode: ListeningMode, at date: Date = .now) {
        generation += 1
        task?.cancel()
        leftAt = date
        store.write(phrases: phrases, mode: mode, leftAt: date)
    }

    func enter(phrases: [Phrase], mode: ListeningMode) {
        generation += 1
        task?.cancel()
        leftAt = nil
        store.write(phrases: phrases, mode: mode, leftAt: nil)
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
