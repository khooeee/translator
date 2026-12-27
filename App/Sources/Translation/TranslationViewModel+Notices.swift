import Foundation
import TranslatorCore

extension TranslationViewModel {
    /// The text is looked up when shown, so it follows the app's language.
    enum Notice: Equatable {
        case session(SessionNotice)
        case needsTwoLanguages

        enum Action: Equatable {
            case openSystemSettings
            case openAPIKeySettings
            case chooseSourceLanguage

            var title: String {
                switch self {
                case .openSystemSettings: String(localized: "Open Settings", bundle: .appLanguage)
                case .openAPIKeySettings: String(localized: "Add API Key", bundle: .appLanguage)
                case .chooseSourceLanguage: String(localized: "Choose From Language", bundle: .appLanguage)
                }
            }
        }

        var message: String {
            switch self {
            case .session(let notice): TranslationViewModel.message(for: notice)
            case .needsTwoLanguages: String(localized: "To converse, set From and To to two different languages.", bundle: .appLanguage)
            }
        }

        var action: Action? {
            switch self {
            case .session(.microphoneDenied): .openSystemSettings
            case .session(.notConfigured), .session(.unauthorized): .openAPIKeySettings
            case .session: nil
            case .needsTwoLanguages: .chooseSourceLanguage
            }
        }
    }

    struct PhraseChanges: Equatable {
        var inserted: [PhraseID] = []
        var updated: [PhraseID] = []
        var removed: [PhraseID] = []
    }

    private nonisolated static func message(for notice: SessionNotice) -> String {
        switch notice {
        case .microphoneDenied:
            String(localized: "Microphone access is off. Turn it on in Settings to translate.", bundle: .appLanguage)
        case .microphoneUnavailable:
            String(localized: "The microphone isn't available right now.", bundle: .appLanguage)
        case .notConfigured:
            String(localized: "Add your Inworld API key to start translating.", bundle: .appLanguage)
        case .unauthorized:
            String(localized: "Inworld didn't accept the API key. Check it in Settings.", bundle: .appLanguage)
        case .usageLimitReached(let retryAfter):
            if let retryAfter, retryAfter < 3600 {
                String(localized: "Inworld's rate limit was reached. Try again in \(Int(retryAfter.rounded(.up))) seconds.", bundle: .appLanguage, locale: AppLanguage.current.locale)
            } else {
                String(localized: "Your Inworld usage limit or credits ran out.", bundle: .appLanguage)
            }
        case .connectionFailed:
            String(localized: "Couldn't reach Inworld. Check your connection and try again.", bundle: .appLanguage)
        case .serviceRejectedRequest:
            String(localized: "Inworld rejected the audio settings. Listening stopped.", bundle: .appLanguage)
        case .stoppedAfterSilence:
            String(localized: "Stopped after a few minutes without speech.", bundle: .appLanguage)
        case .stoppedInBackground:
            String(localized: "Stopped because the app left the screen.", bundle: .appLanguage)
        case .stoppedByInterruption:
            String(localized: "Stopped because another app used the microphone.", bundle: .appLanguage)
        case .translationLimited:
            String(localized: "Inworld is limiting translations. Some phrases won't be translated.", bundle: .appLanguage)
        case .speechUnavailable:
            String(localized: "Couldn't read the translation aloud. Captions will continue.", bundle: .appLanguage)
        }
    }
}
