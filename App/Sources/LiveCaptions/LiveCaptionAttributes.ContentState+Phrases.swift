import Foundation
import TranslatorCore

extension LiveCaptionAttributes.ContentState {
    @MainActor
    init(viewModel: TranslationViewModel, languages: String, theme: ThemePreset) {
        // Don't put a previous session or a reopened file on the Lock Screen.
        let current = viewModel.phrases.lazy.reversed().prefix { $0.id > viewModel.lastPhraseBeforeListening }
        let latest = current.first { $0.isSettled && ($0.showsOnlySource || $0.distinctTranslation != nil) }
        if let latest, let translation = latest.distinctTranslation {
            caption = Self.excerpt(translation)
            original = Self.excerpt(latest.sourceText)
        } else {
            caption = latest.map { Self.excerpt($0.sourceText) }
            original = nil
        }
        self.languages = languages
        status = viewModel.status == .interrupted
            ? String(localized: "Mic paused", bundle: .appLanguage)
            : ConnectionStatusView.describe(viewModel.status).0
        statusSymbol = switch viewModel.status {
        case .listening: "waveform"
        case .waitingForNetwork: "wifi.exclamationmark"
        case .interrupted: "pause.fill"
        case .idle, .starting, .reconnecting, .finishing: "ellipsis"
        }
        isRightToLeft = AppLanguage.current.isRightToLeft
        let palette = theme.palette
        background = palette.canvas.dark
        accent = palette.accent.dark
        secondaryText = palette.secondaryText.dark
    }

    /// Bound both strings well below the combined 4 KB limit, even for
    /// characters made of many Unicode scalars.
    private static func excerpt(_ text: String) -> String {
        String(text.unicodeScalars.prefix(240))
    }
}
