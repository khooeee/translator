import TranslatorCore
import UIKit

/// One turn in a Face to Face half: a single large bubble, on the trailing
/// side for the reader's own words and the leading side for the other person's.
final class FaceToFaceCell: UITableViewCell {
    static let reuseIdentifier = "FaceToFaceCell"

    private let label = UILabel()
    private let bubble = SpeechBubbleView(tail: .leading, fill: TranslationTheme.translated)
    private let row = UIStackView()
    private var speaker = FaceToFaceCaption.Speaker.unknown

    /// Copy actions for VoiceOver, which has no long-press menu.
    var onCopy: ((String) -> Void)?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear

        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true
        label.textAlignment = .natural
        label.translatesAutoresizingMaskIntoConstraints = false
        bubble.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 12, leading: 20, bottom: 18, trailing: 20)
        bubble.addSubview(label)
        let margins = bubble.layoutMarginsGuide

        row.axis = .vertical
        row.isLayoutMarginsRelativeArrangement = true
        row.addArrangedSubview(bubble)
        row.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(row)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: margins.leadingAnchor),
            label.trailingAnchor.constraint(equalTo: margins.trailingAnchor),
            label.topAnchor.constraint(equalTo: margins.topAnchor),
            label.bottomAnchor.constraint(equalTo: margins.bottomAnchor),
            row.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 6),
            row.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -6),
            row.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
        ])

        isAccessibilityElement = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func configure(with caption: FaceToFaceCaption, phrase: Phrase, isSpeaking: Bool, spokenWord: NSRange?) {
        speaker = caption.speaker
        let isReader = caption.speaker == .reader
        bubble.tail = isReader ? .trailing : .leading
        bubble.fillColor = isReader ? TranslationTheme.original : TranslationTheme.translated
        bubble.strokeColor = caption.speaker != .other ? nil : isSpeaking ? TranslationTheme.accent : TranslationTheme.outline
        row.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 0, leading: isReader ? 40 : 0, bottom: 0, trailing: isReader ? 0 : 40)

        label.text = caption.text
        switch caption.style {
        case .live, .pending:
            label.font = TranslationTheme.captionFont(.title2, italic: true)
            label.textColor = TranslationTheme.secondaryText
        case .partial:
            label.font = TranslationTheme.captionFont(.title2, weight: .semibold)
            label.textColor = TranslationTheme.secondaryText
        case .settled:
            label.font = TranslationTheme.captionFont(.title2, weight: .semibold)
            label.textColor = isReader ? .label : TranslationTheme.accent
        case .muted:
            label.font = TranslationTheme.captionFont(.body)
            label.textColor = TranslationTheme.secondaryText
        }
        if let spokenWord { showSpokenWord(spokenWord) }

        accessibilityAttributedLabel = CaptionAccessibility.text(caption.text, language: caption.languageCode)
        accessibilityValue = switch caption.style {
        case _ where isSpeaking && caption.speaker == .other: String(localized: "Speaking", bundle: .appLanguage)
        case .live: String(localized: "Still listening", bundle: .appLanguage)
        case .pending, .partial: String(localized: "Translating", bundle: .appLanguage)
        default: nil
        }
        accessibilityCustomActions = CaptionAccessibility.copyActions(for: phrase) { [weak self] in self?.onCopy?($0) }
    }

    /// Highlights the word being read aloud, which is only ever a translation.
    func showSpokenWord(_ range: NSRange?) {
        guard speaker == .other else { return }
        SpokenWordHighlight.show(range, on: label)
    }
}
