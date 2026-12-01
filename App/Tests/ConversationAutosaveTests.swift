import Foundation
import Testing
import TranslatorCore

struct ConversationAutosaveTests {
    @Test func roundTripsAnUntitledDraftWithALegacyLeaveTime() throws {
        let scratch = try scratch()
        let store = scratch.store
        let phrase = caption("Hola", translation: "Hello")
        store.write(.init(phrases: [phrase], mode: .speech))
        try scratch.addLegacyLeaveTime()

        let saved = try #require(store.load())
        let restored = saved.archive.restoredPhrases()
        #expect(saved.mode == .speech)
        #expect(saved.openFileURL == nil)
        #expect(saved.hasUnsavedChanges)
        #expect(restored.map(\.sourceText) == ["Hola"])
        #expect(restored.map(\.translatedText) == ["Hello"])
        #expect(restored.map(\.timing.startedAt) == [phrase.timing.startedAt])
    }

    @Test func removesADiscardedDraft() throws {
        let scratch = try scratch()
        let store = scratch.store
        store.write(.init(phrases: [caption("Hola", translation: "Hello")], mode: .conversation))
        try #require(store.fileExists)

        store.remove()
        #expect(store.load() == nil)
        #expect(!store.fileExists)
    }

    @Test func deletesTheSnapshotWhenNothingHasSettled() throws {
        let scratch = try scratch()
        let store = scratch.store
        store.write(.init(phrases: [caption("Hola", translation: "Hello")], mode: .conversation))
        let provisional = Phrase(
            id: PhraseID(2),
            sourceText: "still talking",
            sourceState: .provisional,
            timing: PhraseTiming(startedAt: Date(timeIntervalSince1970: 1_800_000_100))
        )
        store.write(.init(phrases: [provisional], mode: .conversation))
        #expect(!store.fileExists)
        #expect(store.load() == nil)
    }

    @Test func reopensACleanFileFromTheLibrary() throws {
        let scratch = try scratch()
        let savedCaption = caption("Hola", translation: "Hello")
        let entry = try scratch.library.write(named: "A conversation", phrases: [savedCaption], mode: .speech)
        scratch.store.write(.init(phrases: [savedCaption], mode: .speech, openFileURL: entry.url, hasUnsavedChanges: false))

        let updatedCaption = caption("Adiós", translation: "Goodbye")
        _ = try scratch.library.overwrite(entry.url, phrases: [updatedCaption], mode: .conversation)
        let restored = try #require(scratch.store.load(library: scratch.library))
        #expect(restored.openFileURL == entry.url)
        #expect(!restored.hasUnsavedChanges)
        #expect(restored.mode == .conversation)
        #expect(restored.archive.restoredPhrases().map(\.sourceText) == ["Adiós"])
    }

    @Test func restoresAnOldDraftAndReopensItCleanAfterSaving() throws {
        let scratch = try scratch()
        let entry = try scratch.library.write(named: "A conversation", phrases: [caption("Hola", translation: "Hello")], mode: .speech)
        let edited = caption("Adiós", translation: "Goodbye")
        scratch.store.write(.init(phrases: [edited], mode: .conversation, openFileURL: entry.url))
        try scratch.addLegacyLeaveTime()

        let draft = try #require(scratch.store.load(library: scratch.library))
        #expect(draft.openFileURL == entry.url)
        #expect(draft.hasUnsavedChanges)
        #expect(draft.mode == .conversation)
        #expect(draft.archive.restoredPhrases().map(\.sourceText) == ["Adiós"])
        let document = try ConversationDocument(data: Data(contentsOf: entry.url), maxPhrases: 2000)
        #expect(document.archive.restoredPhrases().map(\.sourceText) == ["Hola"])

        _ = try scratch.library.overwrite(entry.url, phrases: [edited], mode: .conversation)
        scratch.store.write(.init(phrases: [edited], mode: .conversation, openFileURL: entry.url, hasUnsavedChanges: false))
        let restored = try #require(scratch.store.load(library: scratch.library))
        #expect(restored.openFileURL == entry.url)
        #expect(!restored.hasUnsavedChanges)
        #expect(restored.archive.restoredPhrases().map(\.sourceText) == ["Adiós"])
    }

    @Test func recoversCaptionsWithoutAnOpenFileIfItWasDeleted() throws {
        let scratch = try scratch()
        let phrase = caption("Hola", translation: "Hello")
        let entry = try scratch.library.write(named: "A conversation", phrases: [phrase], mode: .speech)
        scratch.store.write(.init(phrases: [phrase], mode: .speech, openFileURL: entry.url, hasUnsavedChanges: false))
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

        func addLegacyLeaveTime() throws {
            let url = directory.appendingPathComponent("conversation.json")
            let data = try Data(contentsOf: url)
            var snapshot = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
            snapshot["leftAt"] = "2020-01-01T00:00:00Z"
            try JSONSerialization.data(withJSONObject: snapshot).write(to: url, options: .atomic)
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
