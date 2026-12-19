import TranslatorCore
import UIKit

/// One phrase with language labels, the original words, and their translation.
final class PhraseCell: UITableViewCell {
    static let reuseIdentifier = "PhraseCell"

    private let headerLabel = UILabel()
    private let sourceLabel = UILabel()
    private let translationLabel = UILabel()
    private let sourceBubble = SpeechBubbleView(tail: .leading, fill: TranslationTheme.original)
    private let translationBubble = SpeechBubbleView(tail: .trailing, fill: TranslationTheme.translated)
    private let translationRow = UIStackView()
    private lazy var listeningBubbleTap = UITapGestureRecognizer(target: self, action: #selector(tapActiveBubble))

    /// Copy actions for VoiceOver, which has no long-press menu.
    var onCopy: ((String) -> Void)?
    var onTapActiveBubble: (() -> Void)?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear

        for label in [headerLabel, sourceLabel, translationLabel] {
            label.numberOfLines = 0
            label.adjustsFontForContentSizeCategory = true
            label.textAlignment = .natural
        }
        headerLabel.font = TranslationTheme.captionFont(.caption1, weight: .semibold)
        headerLabel.textColor = TranslationTheme.secondaryText

        let sourceRow = UIStackView()
        configureBubble(sourceBubble, label: sourceLabel, row: sourceRow, leading: 0, trailing: 26)
        configureBubble(translationBubble, label: translationLabel, row: translationRow, leading: 26, trailing: 0)
        sourceBubble.addGestureRecognizer(listeningBubbleTap)
        translationBubble.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapActiveBubble)))

        let stack = UIStackView(arrangedSubviews: [headerLabel, sourceRow, translationRow])
        stack.axis = .vertical
        stack.spacing = 3
        stack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8),
            stack.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
        ])

        isAccessibilityElement = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    private func configureBubble(
        _ bubble: SpeechBubbleView, label: UILabel, row: UIStackView, leading: CGFloat, trailing: CGFloat
    ) {
        row.axis = .vertical
        row.isLayoutMarginsRelativeArrangement = true
        row.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 0, leading: leading, bottom: 0, trailing: trailing)
        row.addArrangedSubview(bubble)
        bubble.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 11, leading: 20, bottom: 17, trailing: 20)
        label.translatesAutoresizingMaskIntoConstraints = false
        bubble.addSubview(label)
        let margins = bubble.layoutMarginsGuide
        let bottom = label.bottomAnchor.constraint(equalTo: margins.bottomAnchor)
        // A hidden arranged row collapses to zero height.
        bottom.priority = .defaultHigh
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: margins.leadingAnchor),
            label.trailingAnchor.constraint(equalTo: margins.trailingAnchor),
            label.topAnchor.constraint(equalTo: margins.topAnchor),
            bottom,
        ])
    }

    func configure(with phrase: Phrase, isSpeaking: Bool, spokenWord: NSRange?) {
        let targetName = phrase.targetLanguage.displayName
        let outsideLanguagePair = phrase.translation == .unavailable(.outsideLanguagePair)
        let showsOnlySource = phrase.showsOnlySource
        let isListening = phrase.sourceState == .provisional
        listeningBubbleTap.isEnabled = isListening

        var header: [String] = []
        if isListening {
            header.append(String(localized: "Listening…", bundle: .appLanguage))
        } else if let sourceName = phrase.languageName {
            header.append(showsOnlySource ? sourceName : String(localized: "\(sourceName) → \(targetName)", bundle: .appLanguage))
        } else if phrase.translation != .pending, !outsideLanguagePair {
            header.append(String(localized: "To \(targetName)", bundle: .appLanguage))
        }
        CaptionNote.show(header, for: phrase, isSpeaking: isSpeaking, on: headerLabel)
        translationBubble.strokeColor = isSpeaking ? TranslationTheme.accent : TranslationTheme.outline

        // The source appears at full strength when it is the caption itself.
        sourceLabel.text = phrase.sourceText
        switch phrase.sourceState {
        case .provisional:
            sourceLabel.font = TranslationTheme.captionFont(.body, italic: true)
            sourceLabel.textColor = TranslationTheme.secondaryText
        case .final, .interrupted:
            sourceLabel.font = TranslationTheme.captionFont(showsOnlySource ? .title3 : .body, weight: showsOnlySource ? .semibold : .regular)
            sourceLabel.textColor = showsOnlySource ? .label : TranslationTheme.secondaryText
        }

        // Translation.
        translationLabel.font = TranslationTheme.captionFont(.title3, weight: .semibold)
        translationRow.isHidden = showsOnlySource
        switch phrase.translation {
        case .none:
            translationRow.isHidden = true
        case .pending:
            translationLabel.text = String(localized: "Translating…", bundle: .appLanguage)
            translationLabel.font = TranslationTheme.captionFont(.body, italic: true)
            translationLabel.textColor = TranslationTheme.secondaryText
        case .partial(let text):
            translationLabel.text = text
            translationLabel.textColor = TranslationTheme.secondaryText
        case .completed(let text):
            translationLabel.text = text
            translationLabel.textColor = TranslationTheme.accent
        case .unavailable(let reason):
            translationLabel.text = reason.captionText
            translationLabel.font = TranslationTheme.captionFont(.subheadline, italic: true)
            translationLabel.textColor = TranslationTheme.secondaryText
        }

        if let spokenWord { showSpokenWord(spokenWord) }
        updateAccessibility(for: phrase, isSpeaking: isSpeaking)
    }

    func showSpokenWord(_ range: NSRange?) {
        SpokenWordHighlight.show(range, on: translationLabel)
    }

    @objc private func tapActiveBubble() {
        onTapActiveBubble?()
    }

    private func updateAccessibility(for phrase: Phrase, isSpeaking: Bool) {
        let label = NSMutableAttributedString()
        func append(_ text: String, language: String? = nil) {
            if label.length > 0 {
                label.append(NSAttributedString(string: ". "))
            }
            label.append(CaptionAccessibility.text(text, language: language))
        }
        if let language = phrase.languageName, !phrase.isSpokenInTargetLanguage {
            append(language)
        }
        append(phrase.sourceText, language: phrase.knownLanguageCode)
        if !translationRow.isHidden, let translation = translationLabel.text {
            switch phrase.translation {
            case .partial, .completed:
                append(phrase.targetLanguage.displayName)
                append(translation, language: phrase.targetLanguage.rawValue)
            default:
                append(translation)
            }
        }
        accessibilityAttributedLabel = label

        switch (phrase.sourceState, phrase.translation) {
        case _ where isSpeaking: accessibilityValue = String(localized: "Speaking", bundle: .appLanguage)
        case (.provisional, _): accessibilityValue = String(localized: "Still listening", bundle: .appLanguage)
        case (_, .pending), (_, .partial):
            accessibilityValue = phrase.isSpokenInTargetLanguage ? nil : String(localized: "Translating", bundle: .appLanguage)
        default: accessibilityValue = nil
        }

        accessibilityCustomActions = CaptionAccessibility.copyActions(for: phrase) { [weak self] in self?.onCopy?($0) }
    }
}
