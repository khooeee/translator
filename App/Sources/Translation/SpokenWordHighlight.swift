import UIKit

@MainActor
enum SpokenWordHighlight {
    static func show(_ range: NSRange?, on label: UILabel) {
        guard let text = label.text else { return }
        guard let range else {
            label.text = text
            return
        }

        let value = NSMutableAttributedString(string: text, attributes: [
            .font: label.font as UIFont,
            .foregroundColor: label.textColor as UIColor,
        ])
        apply(range, to: value, background: TranslationTheme.accent.withAlphaComponent(0.22))
        label.attributedText = value
    }

    static func apply(_ range: NSRange?, to text: NSMutableAttributedString, background: UIColor) {
        guard let range, range.location >= 0, range.location < text.length,
              range.length > 0, range.length <= text.length - range.location else { return }
        text.addAttribute(.backgroundColor, value: background, range: range)
    }
}
