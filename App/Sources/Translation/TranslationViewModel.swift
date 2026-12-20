import Foundation
import TranslatorCore

/// What the translation screen shows, kept on the main actor. Consumes the
/// session's events and holds the conversation shown on screen.
@MainActor
final class TranslationViewModel {
    /// Older phrases are dropped past this, so a long session stays bounded.
    nonisolated static let maxPhrases = ConversationArchive.maxCaptions
    static let speaksTranslationsKey = "SpeaksTranslations"
    private static let minimumSpeechQueueDepthForJump = 3
    static let sourceLanguageKey = "SourceLanguage"
    static let targetLanguageKey = "TargetLanguage"

    var onPhrasesChanged: ((PhraseChanges) -> Void)?
    var onStatusChanged: ((SessionStatus) -> Void)?
    var onLevelChanged: ((Float) -> Void)?
    var onNoticeChanged: ((Notice?) -> Void)?
    /// A translation was completed, for VoiceOver to read out.
    var onTranslationCompleted: ((Phrase) -> Void)?
    var onSpeakingChanged: ((PhraseID?) -> Void)?
    var onSpokenWordChanged: ((PhraseID, NSRange?) -> Void)?
    var onSpeaksTranslationsChanged: ((Bool) -> Void)?
    var onSpeechQueueChanged: (() -> Void)?
    var onLanguagesChanged: (() -> Void)?
    var onModeChanged: ((ListeningMode) -> Void)?
    /// The conversation gained its first caption or lost its last, so
    /// `lockedMode` changed.
    var onModeLockChanged: (() -> Void)?
    /// The open file, or whether it has unsaved changes, changed.
    var onFileChanged: (() -> Void)?

    private(set) var phrases: [Phrase] = [] {
        didSet { if phrases.isEmpty != oldValue.isEmpty { onModeLockChanged?() } }
    }
    private(set) var summary: TranscriptSummary?
    private(set) var status: SessionStatus = .idle
    private(set) var notice: Notice?
    /// The phrase whose translation is being spoken aloud.
    private(set) var speaking: PhraseID?
    private(set) var spokenWord: NSRange?
    /// Whether translations are spoken aloud. Remembered between launches.
    var speaksTranslations: Bool
    private var speechQueueDepth = 0
    var isJumpingToLatestSpeech = false
    var sourceLanguage: TranslationLanguage?
    var targetLanguage: TargetLanguage
    /// The mode of the session running now, or of the last one. Sets how the
    /// conversation is shown.
    var mode = ListeningMode.conversation
    /// The library file Save overwrites. Nil until Open, Save, or Save As.
    var openFileURL: URL? {
        didSet { if openFileURL != oldValue { onFileChanged?() } }
    }
    /// True after captions, summary or mode change since the last Open, Save, or Save As.
    var hasUnsavedChanges = false {
        didSet { if hasUnsavedChanges != oldValue { onFileChanged?() } }
    }

    let session: any TranslationSessionControlling
    let liveCaptions = LiveCaptionActivity()
    private(set) var lastPhraseBeforeListening = PhraseID(0)
    let defaults: UserDefaults
    private let hasAPIKey: @MainActor () -> Bool
    private var positions: [PhraseID: Int] = [:]
    private var events: Task<Void, Never>?
    private let autosave = ConversationAutosaveCoordinator()
    private var autosaveSnapshot: ConversationAutosave.Snapshot {
        .init(phrases: phrases, summary: summary, mode: mode, openFileURL: openFileURL, hasUnsavedChanges: hasUnsavedChanges)
    }

    init(session: any TranslationSessionControlling, defaults: UserDefaults = .standard, hasAPIKey: @escaping @MainActor () -> Bool) {
        self.session = session
        self.defaults = defaults
        self.hasAPIKey = hasAPIKey
        speaksTranslations = defaults.bool(forKey: Self.speaksTranslationsKey)
        sourceLanguage = defaults.string(forKey: Self.sourceLanguageKey).flatMap(TranslationLanguage.init(rawValue:))
        targetLanguage = defaults.string(forKey: Self.targetLanguageKey).flatMap(TargetLanguage.init(rawValue:)) ?? .english
        events = Task { [weak self, events = session.events] in
            for await event in events {
                self?.apply(event)
            }
        }
        if speaksTranslations {
            Task { [session] in await session.setSpeaksTranslations(true) }
        }
    }

    deinit {
        events?.cancel()
    }

    var isRunning: Bool { status.isRunning }
    var canChangeLanguages: Bool { status == .idle }
    /// Converse translates both ways, so it needs two different languages.
    var canConverse: Bool { sourceLanguage != nil && sourceLanguage != targetLanguage }
    var canJumpToLatestSpeech: Bool {
        speaksTranslations && isRunning && !isJumpingToLatestSpeech
            && speechQueueDepth >= Self.minimumSpeechQueueDepthForJump
    }

    func phrase(for id: PhraseID) -> Phrase? {
        positions[id].map { phrases[$0] }
    }

    // MARK: Actions

    func toggle(_ mode: ListeningMode) {
        if isRunning {
            stop()
        } else {
            start(mode)
        }
    }

    func start(_ mode: ListeningMode) {
        guard !isRunning else { return }
        guard hasAPIKey() else {
            show(.session(.notConfigured))
            return
        }
        guard lockedMode == nil || lockedMode == mode else { return }
        guard mode != .conversation || canConverse else {
            show(.needsTwoLanguages)
            return
        }
        show(nil)
        if setMode(mode) {
            hasUnsavedChanges = true
            autosave.schedule(autosaveSnapshot)
        }
        let sourceLanguage = self.sourceLanguage
        let targetLanguage = self.targetLanguage
        lastPhraseBeforeListening = phrases.last?.id ?? PhraseID(0)
        apply(.status(.starting))
        Task {
            await session.start(sourceLanguage: sourceLanguage, targetLanguage: targetLanguage, mode: mode)
        }
    }

    func stop(notice: SessionNotice? = nil) {
        Task { await session.stop(notice: notice) }
    }

    func dismissNotice() {
        show(nil)
    }

    /// A notice asking for a key is out of date once the key changes.
    func apiKeyChanged() {
        guard notice?.action == .openAPIKeySettings else { return }
        show(nil)
    }

    func clear() {
        summary = nil
        openFileURL = nil
        hasUnsavedChanges = false
        autosave.discard()
        let removed = phrases.filter(\.isSettled).map(\.id)
        guard !removed.isEmpty else { return }
        let keep = phrases.filter { !$0.isSettled }
        phrases = keep
        reindex()
        onPhrasesChanged?(PhraseChanges(removed: removed))
    }

    /// Restores the open file and any recoverable captions. Listening stays stopped.
    func restoreAutosavedConversation() {
        guard status == .idle, let saved = autosave.restore() else { return }
        mode = saved.mode
        replaceConversation(with: saved.archive)
        openFileURL = saved.openFileURL
        hasUnsavedChanges = saved.hasUnsavedChanges
    }

    func openSavedFile(_ archive: ConversationArchive, mode: ListeningMode?, url: URL) -> Bool {
        guard status == .idle else { return false }
        if let mode { setMode(mode) }
        replaceConversation(with: archive)
        noteSaved(to: url)
        return true
    }

    func persistAutosave() {
        autosave.persist(autosaveSnapshot)
    }

    func storeSummary(_ result: TranscriptSummary) {
        summary = result
        hasUnsavedChanges = true
        persistAutosave()
    }

    /// Returns whether the mode changed.
    @discardableResult
    private func setMode(_ newMode: ListeningMode) -> Bool {
        guard mode != newMode else { return false }
        mode = newMode
        onModeChanged?(newMode)
        return true
    }

    private func replaceConversation(with archive: ConversationArchive) {
        let previous = phrases.map(\.id)
        let previousIDs = Set(previous)
        phrases = archive.restoredPhrases()
        summary = archive.summary
        reindex()
        let current = phrases.map(\.id)
        onPhrasesChanged?(PhraseChanges(
            inserted: current.filter { !previousIDs.contains($0) },
            updated: current.filter(previousIDs.contains),
            removed: previous.filter { positions[$0] == nil }
        ))
    }

    // MARK: Events

    func apply(_ event: SessionEvent) {
        switch event {
        case .status(let newStatus):
            guard status != newStatus else { return }
            status = newStatus
            onStatusChanged?(newStatus)
        case .level(let level):
            onLevelChanged?(level)
        case .notice(let sessionNotice):
            show(.session(sessionNotice))
        case .phrase(let phrase):
            upsert(phrase)
        case .removed(let id):
            guard let index = positions[id] else { return }
            phrases.remove(at: index)
            summary = nil
            reindex()
            hasUnsavedChanges = true
            onPhrasesChanged?(PhraseChanges(removed: [id]))
            autosave.schedule(autosaveSnapshot)
        case .speaking(let id):
            guard id != speaking else { return }
            let previous = speaking
            speaking = id
            spokenWord = nil
            onSpeakingChanged?(id)
            // The phrases that started and stopped being spoken show it.
            let changed = [previous, id].compactMap { $0 }.filter { positions[$0] != nil }
            if !changed.isEmpty {
                onPhrasesChanged?(PhraseChanges(updated: changed))
            }
        case .spokenWord(let id, let range):
            guard id == speaking, range != spokenWord else { return }
            spokenWord = range
            onSpokenWordChanged?(id, range)
        case .speechQueueDepth(let count):
            speechQueueDepth = count
            if count < Self.minimumSpeechQueueDepthForJump { isJumpingToLatestSpeech = false }
            onSpeechQueueChanged?()
        }
    }

    private func upsert(_ phrase: Phrase) {
        summary = nil
        hasUnsavedChanges = true
        defer { autosave.schedule(autosaveSnapshot) }
        if let index = positions[phrase.id] {
            let wasCompleted = phrases[index].translatedText != nil
            phrases[index] = phrase
            onPhrasesChanged?(PhraseChanges(updated: [phrase.id]))
            if !wasCompleted, phrase.translatedText != nil {
                onTranslationCompleted?(phrase)
            }
            return
        }
        var changes = PhraseChanges()
        // IDs grow in the order phrases were heard, so new ones nearly always
        // go at the end; insert in order regardless.
        let index = phrases.lastIndex { $0.id < phrase.id }.map { $0 + 1 } ?? 0
        phrases.insert(phrase, at: index)
        changes.inserted = [phrase.id]
        if phrases.count > Self.maxPhrases {
            let overflow = phrases.prefix(phrases.count - Self.maxPhrases)
            changes.removed = overflow.map(\.id)
            phrases.removeFirst(overflow.count)
        }
        reindex()
        onPhrasesChanged?(changes)
    }

    private func reindex() {
        positions = Dictionary(uniqueKeysWithValues: phrases.enumerated().map { ($1.id, $0) })
    }

    func show(_ newNotice: Notice?) {
        guard notice != newNotice else { return }
        notice = newNotice
        onNoticeChanged?(newNotice)
    }
}
