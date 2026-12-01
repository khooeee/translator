import Foundation
import Testing
import TranslatorCore

struct ConversationAutosaveTests {
    @Test func restoresAForegroundDeathAtAnyAge() {
        let now = Date(timeIntervalSince1970: 10_000_000)
        #expect(ConversationAutosave.shouldRestore(leftAt: nil, now: now))
    }

    @Test func restoresWithinTenMinutesOfLeaving() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let left = now.addingTimeInterval(-ConversationAutosave.resumeWindow)
        #expect(ConversationAutosave.shouldRestore(leftAt: left, now: now))
        #expect(!ConversationAutosave.shouldRestore(leftAt: left.addingTimeInterval(-1), now: now))
    }

    @Test func roundTripsCaptionsModeAndLeaveTime() throws {
        let scratch = try scratch()
        let store = scratch.store
        let left = Date(timeIntervalSince1970: 1_800_000_000)
        let phrase = caption("Hola", translation: "Hello")
        store.write(.init(phrases: [phrase], mode: .speech), leftAt: left)

        let saved = try #require(store.load(now: left.addingTimeInterval(60)))
        let restored = saved.archive.restoredPhrases()
        #expect(saved.mode == .speech)
        #expect(saved.leftAt == left)
        #expect(saved.openFileURL == nil)
        #expect(saved.hasUnsavedChanges)
        #expect(restored.map(\.sourceText) == ["Hola"])
        #expect(restored.map(\.translatedText) == ["Hello"])
        #expect(restored.map(\.timing.startedAt) == [phrase.timing.startedAt])
    }

    @Test func dropsASnapshotLeftTooLongAgo() throws {
        let scratch = try scratch()
        let store = scratch.store
        let left = Date(timeIntervalSince1970: 1_800_000_000)
        store.write(.init(phrases: [caption("Hola", translation: "Hello")], mode: .conversation), leftAt: left)

        #expect(store.load(now: left.addingTimeInterval(ConversationAutosave.resumeWindow + 1)) == nil)
        #expect(!store.fileExists)
    }

    @Test func deletesTheSnapshotWhenNothingHasSettled() throws {
        let scratch = try scratch()
        let store = scratch.store
        store.write(.init(phrases: [caption("Hola", translation: "Hello")], mode: .conversation), leftAt: nil)
        let provisional = Phrase(
            id: PhraseID(2),
            sourceText: "still talking",
            sourceState: .provisional,
            timing: PhraseTiming(startedAt: Date(timeIntervalSince1970: 1_800_000_100))
        )
        store.write(.init(phrases: [provisional], mode: .conversation), leftAt: nil)
        #expect(!store.fileExists)
        #expect(store.load() == nil)
    }

    @Test func reopensACleanFileFromTheLibrary() throws {
        let scratch = try scratch()
        let savedCaption = caption("Hola", translation: "Hello")
        let entry = try scratch.library.write(named: "A conversation", phrases: [savedCaption], mode: .speech)
        scratch.store.write(.init(phrases: [savedCaption], mode: .speech, openFileURL: entry.url, hasUnsavedChanges: false), leftAt: nil)

        let updatedCaption = caption("Adiós", translation: "Goodbye")
        _ = try scratch.library.overwrite(entry.url, phrases: [updatedCaption], mode: .conversation)
        let restored = try #require(scratch.store.load(library: scratch.library))
        #expect(restored.openFileURL == entry.url)
        #expect(!restored.hasUnsavedChanges)
        #expect(restored.mode == .conversation)
        #expect(restored.archive.restoredPhrases().map(\.sourceText) == ["Adiós"])
    }

    @Test func keepsTheFileOpenAfterUnsavedCaptionsExpire() throws {
        let scratch = try scratch()
        let left = Date(timeIntervalSince1970: 1_800_000_000)
        let entry = try scratch.library.write(named: "A conversation", phrases: [caption("Hola", translation: "Hello")], mode: .speech)
        let edited = caption("Adiós", translation: "Goodbye")
        scratch.store.write(.init(phrases: [edited], mode: .conversation, openFileURL: entry.url), leftAt: left)

        let recent = try #require(scratch.store.load(now: left, library: scratch.library))
        #expect(recent.openFileURL == entry.url)
        #expect(recent.hasUnsavedChanges)
        #expect(recent.mode == .conversation)
        #expect(recent.archive.restoredPhrases().map(\.sourceText) == ["Adiós"])

        let later = left.addingTimeInterval(ConversationAutosave.resumeWindow + 1)
        let restored = try #require(scratch.store.load(now: later, library: scratch.library))
        #expect(restored.openFileURL == entry.url)
        #expect(!restored.hasUnsavedChanges)
        #expect(restored.mode == .speech)
        #expect(restored.archive.restoredPhrases().map(\.sourceText) == ["Hola"])
    }

    @Test func recoversCaptionsWithoutAnOpenFileIfItWasDeleted() throws {
        let scratch = try scratch()
        let phrase = caption("Hola", translation: "Hello")
        let entry = try scratch.library.write(named: "A conversation", phrases: [phrase], mode: .speech)
        scratch.store.write(.init(phrases: [phrase], mode: .speech, openFileURL: entry.url, hasUnsavedChanges: false), leftAt: nil)
        try scratch.library.delete(entry.url)

        let restored = try #require(scratch.store.load(library: scratch.library))
        #expect(restored.openFileURL == nil)
        #expect(restored.hasUnsavedChanges)
        #expect(restored.archive.restoredPhrases().map(\.sourceText) == ["Hola"])
    }

    private func scratch() throws -> Scratch {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return Scratch(directory: directory, store: ConversationAutosave(directory: directory))
    }

    private final class Scratch {
        let store: ConversationAutosave
        private let directory: URL
        var library: ConversationLibrary {
            ConversationLibrary(directory: directory.appendingPathComponent("Library", isDirectory: true))
        }

        init(directory: URL, store: ConversationAutosave) {
            self.directory = directory
            self.store = store
        }

        deinit {
            try? FileManager.default.removeItem(at: directory)
        }
    }

    private func caption(_ source: String, translation: String) -> Phrase {
        Phrase(
            id: PhraseID(1),
            sourceText: source,
            sourceState: .final,
            translation: .completed(translation),
            languageCode: "es",
            targetLanguage: .english,
            timing: PhraseTiming(startedAt: Date(timeIntervalSince1970: 1_800_000_000))
        )
    }
}
