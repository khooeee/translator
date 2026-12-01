import TranslatorCore
import UIKit

/// One paragraph of a talk in the reading view: the translation as prose,
/// with the original folded to one line beneath it until tapped. Tapping the
/// text of the paragraph being spoken follows it instead.
final class ReadingCell: UITableViewCell {
    static let reuseIdentifier = "ReadingCell"

    private let noteLabel = UILabel()
    private let paragraphLabel = UILabel()
    private let originalLabel = UILabel()

    var onCopy: ((String) -> Void)?
    var onToggleOriginal: (() -> Void)?
    var onTapSpokenParagraph: (() -> Void)?
    var onTapCaptionStatus: (() -> Void)?
    private var isListening = false
    private var isSpeaking = false

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear

        for label in [noteLabel, paragraphLabel, originalLabel] {
            label.numberOfLines = 0
            label.adjustsFontForContentSizeCategory = true
            label.textAlignment = .natural
        }
        noteLabel.font = TranslationTheme.captionFont(.caption1, weight: .semibold)
        originalLabel.font = TranslationTheme.captionFont(.footnote)
        originalLabel.textColor = TranslationTheme.secondaryText

        let stack = UIStackView(arrangedSubviews: [noteLabel, paragraphLabel, originalLabel])
        stack.axis = .vertical
        stack.spacing = 4
        stack.setCustomSpacing(6, after: paragraphLabel)
        stack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 10),
            stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -10),
            stack.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
        ])
        contentView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tap)))

        isAccessibilityElement = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    @objc private func tap(_ sender: UITapGestureRecognizer) {
        if (isListening || isSpeaking), noteLabel.bounds.contains(sender.location(in: noteLabel)) {
            onTapCaptionStatus?()
        } else if isSpeaking, paragraphLabel.bounds.contains(sender.location(in: paragraphLabel)) {
            onTapSpokenParagraph?()
        } else if !originalLabel.isHidden {
            onToggleOriginal?()
        }
    }

    override func accessibilityActivate() -> Bool {
        guard !originalLabel.isHidden else { return false }
        onToggleOriginal?()
        return true
    }

    func configure(with phrase: Phrase, isSpeaking: Bool, spokenWord: NSRange?, showsOriginal: Bool) {
        let showsOnlySource = phrase.isSpokenInTargetLanguage || phrase.translation == .unavailable(.outsideLanguagePair)
        var notes: [String] = []
        var paragraph = phrase.sourceText
        var settled = false
        isListening = phrase.sourceState == .provisional
        self.isSpeaking = isSpeaking

        switch (phrase.sourceState, phrase.translation) {
        case (.provisional, _):
            notes.append(String(localized: "Listening…"))
        case _ where showsOnlySource:
            settled = phrase.isSettled
        case (_, .none), (_, .pending):
            notes.append(String(localized: "Translating…"))
        case (_, .partial(let text)):
            paragraph = text
        case (_, .completed(let text)):
            paragraph = text
            settled = true
        case (_, .unavailable(let reason)):
            notes.append(PhraseCell.describe(reason))
        }
        if phrase.sourceState == .interrupted {
            notes.append(String(localized: "cut off"))
        }
        if isSpeaking {
            notes.append(String(localized: "Speaking"))
        }
        noteLabel.text = notes.joined(separator: " · ")
        noteLabel.isHidden = notes.isEmpty
        noteLabel.textColor = isSpeaking ? TranslationTheme.accent : TranslationTheme.secondaryText

        paragraphLabel.text = paragraph
        paragraphLabel.font = TranslationTheme.captionFont(.title3, italic: phrase.sourceState == .provisional)
        paragraphLabel.textColor = isSpeaking ? TranslationTheme.accent : settled ? .label : TranslationTheme.secondaryText

        // The original folds under its translation once there is one.
        originalLabel.isHidden = paragraph == phrase.sourceText
        originalLabel.text = phrase.sourceText
        originalLabel.numberOfLines = showsOriginal ? 0 : 1

        if let spokenWord { showSpokenWord(spokenWord) }
        updateAccessibility(for: phrase, paragraph: paragraph, isSpeaking: isSpeaking, showsOriginal: showsOriginal)
    }

    func showSpokenWord(_ range: NSRange?) {
        SpokenWordHighlight.show(range, on: paragraphLabel)
    }

    private func updateAccessibility(for phrase: Phrase, paragraph: String, isSpeaking: Bool, showsOriginal: Bool) {
        let translated = paragraph != phrase.sourceText
        let language = translated ? phrase.targetLanguage.rawValue : phrase.languageCode.flatMap { $0 == "und" ? nil : $0 }
        let label = NSMutableAttributedString(
            string: paragraph,
            attributes: language.map { [.accessibilitySpeechLanguage: $0] } ?? [:]
        )
        if translated, showsOriginal {
            label.append(NSAttributedString(string: ". "))
            let attributes: [NSAttributedString.Key: Any] = phrase.languageCode.map { [.accessibilitySpeechLanguage: $0] } ?? [:]
            label.append(NSAttributedString(string: phrase.sourceText, attributes: attributes))
        }
        accessibilityAttributedLabel = label
        accessibilityValue = noteLabel.isHidden ? nil : noteLabel.text
        accessibilityHint = translated
            ? (showsOriginal ? String(localized: "Hides the original.") : String(localized: "Shows the original."))
            : nil

        var actions: [UIAccessibilityCustomAction] = []
        if let translation = phrase.translatedText, !phrase.isSpokenInTargetLanguage {
            actions.append(UIAccessibilityCustomAction(name: String(localized: "Copy Translation")) { [weak self] _ in
                self?.onCopy?(translation)
                return true
            })
        }
        let source = phrase.sourceText
        actions.append(UIAccessibilityCustomAction(name: String(localized: "Copy original")) { [weak self] _ in
            self?.onCopy?(source)
            return true
        })
        accessibilityCustomActions = actions
    }
}
