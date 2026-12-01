import Foundation
import Testing
import TranslatorCore

struct ConversationLibraryTests {
    private let zone = TimeZone(secondsFromGMT: 0)!
    private let moment = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func namesAFileWithTheLocalDateAndTime() {
        #expect(ConversationLibrary.filename(for: moment, existing: [], timeZone: zone) == "2027-01-15 08-00-00.json")
    }

    @Test func suggestsJustTheLocalCalendarDateWithATwoDigitYear() throws {
        let newYear = try #require(ISO8601DateFormatter().date(from: "2027-01-01T00:30:00Z"))
        let west = try #require(TimeZone(secondsFromGMT: -8 * 3600))
        #expect(ConversationLibrary.suggestedDateName(for: newYear, timeZone: zone) == "27-01-01")
        #expect(ConversationLibrary.suggestedDateName(for: newYear, timeZone: west) == "26-12-31")
    }

    @Test func suffixesASecondFileInTheSameSecond() {
        let taken: Set<String> = ["2027-01-15 08-00-00.json", "2027-01-15 08-00-00-2.json"]
        #expect(ConversationLibrary.filename(for: moment, existing: taken, timeZone: zone) == "2027-01-15 08-00-00-3.json")
    }

    @Test func titlesFromTheFirstCaption() {
        let archive = ConversationArchive(phrases: [caption("  Hello\nthere  ", translation: "Hi")])
        #expect(archive.displayTitle(fallback: "fallback") == "Hello there")
        #expect(archive.captionCount == 1)
    }

    @Test func titlesFromTheDateWhenTheCaptionIsBlank() {
        let archive = ConversationArchive(phrases: [caption(" \n ", translation: "Hi")])
        #expect(archive.displayTitle(fallback: "2027-01-15 08-00-00") == "2027-01-15 08-00-00")
    }

    @Test func titlesAChosenNameAsIsAndADateBasedNameByItsFirstCaption() {
        let archive = ConversationArchive(phrases: [caption("Hola", translation: "Hello")])
        let blank = ConversationArchive(phrases: [caption(" ", translation: "Hi")])
        #expect(ConversationLibrary.title(forFileNamed: "Trip to Lisbon", archive: archive, fallback: "x") == "Trip to Lisbon")
        #expect(ConversationLibrary.title(forFileNamed: "27-01-15", archive: archive, fallback: "x") == "Hola")
        #expect(ConversationLibrary.title(forFileNamed: "2027-01-15 08-00-00", archive: archive, fallback: "x") == "Hola")
        #expect(ConversationLibrary.title(forFileNamed: "2027-01-15 08-00-00", archive: blank, fallback: "x") == "x")
    }

    @Test func roundTripsModeAndSaveTime() throws {
        let archive = ConversationArchive(phrases: [caption("Hola", translation: "Hello")])
        let document = ConversationDocument(archive: archive, mode: .speech, savedAt: moment)
        let loaded = try ConversationDocument(data: try document.encoded(), maxPhrases: 2000)
        #expect(loaded.mode == .speech)
        #expect(loaded.savedAt == moment)
        #expect(loaded.archive.restoredPhrases().map(\.sourceText) == ["Hola"])
    }

    @Test func opensAnOlderFileThatHasNoModeOrSaveTime() throws {
        let data = try ConversationArchive(phrases: [caption("Hola", translation: "Hello")]).encoded()
        let loaded = try ConversationDocument(data: data, maxPhrases: 2000)
        #expect(loaded.mode == nil)
        #expect(loaded.savedAt == nil)
        #expect(loaded.archive.displayTitle(fallback: "fallback") == "Hola")
    }

    @Test func savesOverwritesAndListsNewestFirst() throws {
        let scratch = try scratch()
        let library = scratch.library
        let first = try library.write(named: ConversationLibrary.stamp(for: moment), phrases: [caption("Earlier", translation: "Antes")], mode: .conversation, at: moment)
        let later = moment.addingTimeInterval(60)
        let second = try library.write(named: ConversationLibrary.stamp(for: later), phrases: [caption("Later", translation: "Después")], mode: .speech, at: later)
        #expect(first.title == "Earlier")

        let replaced = try library.overwrite(first.url, phrases: [caption("Changed", translation: "Cambió")], mode: .speech)
        #expect(replaced.url.lastPathComponent == first.url.lastPathComponent)
        #expect(replaced.savedAt == moment)
        #expect(replaced.title == "Changed")
        #expect(replaced.mode == .speech)

        let listed = library.entries()
        #expect(listed.map(\.title) == ["Later", "Changed"])
        try library.delete(second.url)
        #expect(library.entries().map(\.title) == ["Changed"])
    }

    @Test func recognizesDateBasedNames() {
        #expect(ConversationLibrary.isStamped("27-01-15"))
        #expect(ConversationLibrary.isStamped("2027-01-15 08-00-00"))
        #expect(ConversationLibrary.isStamped("2027-01-15 08-00-00-12"))
        #expect(!ConversationLibrary.isStamped("Trip to Lisbon"))
        #expect(!ConversationLibrary.isStamped("27-01-15 notes"))
        #expect(!ConversationLibrary.isStamped("2027-01-15 notes"))
    }

    @Test func savesUnderAChosenNameAndTitlesTheRowWithIt() throws {
        let scratch = try scratch()
        let library = scratch.library
        let named = try library.write(named: "Trip to Lisbon", phrases: [caption("Hola", translation: "Hello")], mode: .conversation, at: moment)
        #expect(named.url == library.url(named: "Trip to Lisbon"))
        #expect(named.title == "Trip to Lisbon")
        #expect(named.savedAt == moment)

        let later = moment.addingTimeInterval(60)
        let replaced = try library.write(named: "Trip to Lisbon", phrases: [caption("Adiós", translation: "Bye")], mode: .speech, at: later)
        #expect(replaced.url == named.url)
        #expect(replaced.savedAt == later)
        #expect(replaced.mode == .speech)
        #expect(library.entries().count == 1)

        let overwritten = try library.overwrite(named.url, phrases: [caption("Otra", translation: "Another")], mode: .speech)
        #expect(overwritten.title == "Trip to Lisbon")
    }

    @Test func importsAnOutsideFileUnderANewName() throws {
        let scratch = try scratch()
        let outside = scratch.directory.appendingPathComponent("elsewhere.json")
        let original = ConversationDocument(phrases: [caption("Outside", translation: "Afuera")], mode: .speech, savedAt: moment)
        try original.encoded().write(to: outside)
        let imported = try scratch.library.importFile(at: outside, now: moment.addingTimeInterval(120))
        #expect(imported.url.deletingLastPathComponent().standardizedFileURL == scratch.library.directory.standardizedFileURL)
        #expect(imported.url.lastPathComponent == "\(ConversationLibrary.stamp(for: moment.addingTimeInterval(120))).json")
        #expect(imported.title == "Outside")
        #expect(imported.mode == .speech)
        #expect(imported.savedAt == moment.addingTimeInterval(120))
    }

    private func scratch() throws -> Scratch {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let library = ConversationLibrary(directory: directory.appendingPathComponent("Translator", isDirectory: true))
        return Scratch(directory: directory, library: library)
    }

    private final class Scratch {
        let library: ConversationLibrary
        let directory: URL

        init(directory: URL, library: ConversationLibrary) {
            self.directory = directory
            self.library = library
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
            timing: PhraseTiming(startedAt: moment)
        )
    }
}
