import Foundation

extension TranslationSession {
    // MARK: - Results in

    func handle(_ event: STTEvent, connectionID id: Int, runID: Int, languages: Languages) async {
        // Results from a connection that has been replaced are stale.
        guard id == connectionID else { return }
        switch event {
        case .interim(let text):
            let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { return }
            lastActivity = now()
            heldAt = nil
            await commitHeldTextIfLanguageSwitched(to: text, languages: languages, runID: runID)
            show(SentenceText.join(heldText, text), languages: languages)
            if turnStartedAt == nil {
                resetTurnTimer(startingAt: now())
            }
        case .final(let text):
            lastActivity = now()
            isSpeechActive = false
            await finishTurn(text, languages: languages, runID: runID)
        case .speechStarted:
            isSpeechActive = true
        case .speechStopped:
            if isSpeechActive, heldAt != nil { heldAt = now() }
            isSpeechActive = false
        case .usage:
            break
        }
    }

    private func finishTurn(_ text: String, languages: Languages, runID: Int) async {
        guard let gathering = configuration.turnTaking(for: languages.mode).sentences else {
            await commit(text: text, as: .final, languages: languages, runID: runID)
            return
        }
        await commitHeldTextIfLanguageSwitched(to: text, languages: languages, runID: runID)

        let combined = SentenceText.join(heldText, text)
        let (complete, remainder) = SentenceText.splitAtLastSentence(combined)
        let startedAt = current?.timing.startedAt ?? now()
        let canWait = Self.containsSpeech(combined)
            && now().timeIntervalSince(startedAt) < gathering.maxPhraseDuration.timeInterval
        if gathering.waitsForPause, canWait {
            hold(combined, languages: languages)
        } else if Self.containsSpeech(complete) {
            await commit(text: complete, as: .final, languages: languages, runID: runID,
                         keeping: Self.containsSpeech(remainder) ? remainder : "")
        } else if canWait {
            hold(combined, languages: languages)
        } else {
            await commit(text: combined, as: .final, languages: languages, runID: runID)
        }
    }

    /// In Converse, a reply in the other language sends the held words
    /// to translation at once and starts its own caption.
    private func commitHeldTextIfLanguageSwitched(to text: String, languages: Languages, runID: Int) async {
        guard languages.bidirectional, let first = languages.source, !heldText.isEmpty,
              let previous = TranscriptLanguage.source(in: heldText, between: first, and: languages.target),
              let incoming = TranscriptLanguage.source(in: text, between: first, and: languages.target),
              previous != incoming else { return }
        await commit(text: heldText, as: .final, languages: languages, runID: runID)
    }

    /// Shows the open phrase's text so far, starting a phrase if none is open.
    func show(_ text: String, languages: Languages) {
        if var phrase = current {
            guard phrase.sourceText != text else { return }
            phrase.sourceText = text
            current = phrase
            emit(.phrase(phrase))
        } else {
            let phrase = makePhrase(text, languages: languages)
            current = phrase
            emit(.phrase(phrase))
        }
    }

    private func hold(_ text: String, languages: Languages) {
        heldText = text
        heldAt = now()
        resetTurnTimer()
        show(heldText, languages: languages)
    }

    func flushHeldPhraseIfQuiet(at time: Date, pause: Duration, languages: Languages, runID: Int) async {
        guard !isSpeechActive, let heldAt, time.timeIntervalSince(heldAt) >= pause.timeInterval else { return }
        await commitCurrentPhrase(as: .final, languages: languages, runID: runID)
    }

    /// Commits the open phrase with its last provisional text, when no final
    /// result is going to arrive for it.
    func commitCurrentPhrase(as state: Phrase.SourceState, languages: Languages, runID: Int? = nil) async {
        guard let current else { return }
        await commit(text: current.sourceText, as: state, languages: languages, runID: runID)
    }

    /// Queues the finished caption and leaves any unfinished text on screen.
    private func commit(
        text: String,
        as state: Phrase.SourceState,
        languages: Languages,
        runID: Int?,
        keeping remainder: String = ""
    ) async {
        let existing = current
        resetTurnTimer()
        heldText = remainder
        heldAt = remainder.isEmpty ? nil : now()

        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard Self.containsSpeech(text) else {
            current = nil
            // Noise can produce an interim that the final then retracts.
            if let existing {
                emit(.removed(existing.id))
            }
            return
        }

        let timestamp = now()
        var phrase = existing ?? makePhrase(text, languages: languages)
        phrase.sourceText = text
        phrase.sourceState = state
        phrase.translation = .pending
        phrase.timing.finalizedAt = timestamp
        translating[phrase.id] = phrase
        if speaksTranslations, let runID, isCurrent(runID), !suspended {
            speechBacklog.append(SpeechSlot(id: phrase.id, language: phrase.targetLanguage))
        }
        emit(.phrase(phrase))
        current = remainder.isEmpty ? nil : makePhrase(remainder, languages: languages)
        if let current { emit(.phrase(current)) }
        await pipeline.submit(
            id: phrase.id,
            text: text,
            sourceLanguage: languages.source,
            targetLanguage: languages.target,
            bidirectional: languages.bidirectional,
            mode: languages.mode
        )
    }

    /// Starts timing a new turn, or stops timing with nil.
    private func resetTurnTimer(startingAt start: Date? = nil) {
        turnStartedAt = start
        endTurnRequested = false
    }

    private func makePhrase(_ text: String, languages: Languages) -> Phrase {
        Phrase(
            id: makePhraseID(),
            sourceText: text,
            languageCode: languages.fixedSourceCode,
            targetLanguage: languages.target,
            timing: PhraseTiming(startedAt: now())
        )
    }

    func makePhraseID() -> PhraseID {
        defer { nextPhraseID += 1 }
        return PhraseID(nextPhraseID)
    }

    /// Whether the text has any letters or digits, as opposed to being empty
    /// or only punctuation.
    static func containsSpeech(_ text: String) -> Bool {
        text.unicodeScalars.contains { CharacterSet.alphanumerics.contains($0) }
    }

    // MARK: - Translations in

    func observeTranslations() {
        guard translationObserver == nil else { return }
        translationObserver = Task { [weak self, updates = pipeline.updates] in
            for await update in updates {
                await self?.apply(update)
            }
        }
    }

    func apply(_ update: TranslationPipeline.Update) {
        // A settled phrase is no longer tracked, so nothing can change it again.
        guard var phrase = translating[update.id] else { return }
        switch update.kind {
        case .pending:
            guard phrase.translation != .pending else { return }
            phrase.translation = .pending
        case .language(let code, let target):
            phrase.languageCode = code
            phrase.targetLanguage = target ?? phrase.targetLanguage
        case .partial(let text):
            if phrase.timing.translationStartedAt == nil {
                phrase.timing.translationStartedAt = now()
            }
            phrase.translation = .partial(text)
        case .completed(let text, let language, let target):
            let timestamp = now()
            phrase.timing.translationStartedAt = phrase.timing.translationStartedAt ?? timestamp
            phrase.timing.translationCompletedAt = timestamp
            phrase.languageCode = language ?? phrase.languageCode
            phrase.targetLanguage = target ?? phrase.targetLanguage
            phrase.translation = .completed(text)
        case .unavailable(let reason, let error):
            phrase.translation = .unavailable(reason)
            noteTranslationFailure(error)
        }
        translating[phrase.id] = phrase.isSettled ? nil : phrase
        emit(.phrase(phrase))
        if phrase.isSettled {
            settleSpeech(for: phrase)
        }
    }

    func noteTranslationFailure(_ error: ServiceError?) {
        switch error {
        case .unauthorized:
            if let run {
                beginStop(runID: run.id, notice: .unauthorized)
            }
        case .rateLimited, .quotaExceeded:
            if !translationLimitNoticed {
                translationLimitNoticed = true
                emit(.notice(.translationLimited))
            }
        default:
            break
        }
    }
}
