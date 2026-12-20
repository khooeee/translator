import UIKit

/// A caption's text laid out in lines, so a long caption can be drawn in part.
@MainActor
struct CaptionFrameText {
    private struct Line {
        let glyphs: NSRange
        let frame: CGRect
    }

    // The storage owns the layout manager, so it is kept alongside.
    private let storage: NSTextStorage
    private let layoutManager: NSLayoutManager
    private let lines: [Line]
    /// The line holding the word being read aloud.
    private let spokenLine: Int?

    init(_ text: String, size: CGFloat, weight: UIFont.Weight, color: UIColor, width: CGFloat,
         spokenWord: NSRange? = nil, lineBreakMode: NSLineBreakMode = .byWordWrapping) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .natural
        paragraph.lineBreakMode = lineBreakMode
        let caption = NSMutableAttributedString(string: text, attributes: [
            .font: UIFont.systemFont(ofSize: size, weight: weight),
            .foregroundColor: color,
            .paragraphStyle: paragraph,
        ])
        SpokenWordHighlight.apply(spokenWord, to: caption, background: TranslationTheme.accent.withAlphaComponent(0.34))

        let storage = NSTextStorage(attributedString: caption)
        let layoutManager = NSLayoutManager()
        let container = NSTextContainer(size: CGSize(width: width, height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        layoutManager.addTextContainer(container)
        storage.addLayoutManager(layoutManager)
        var found: [Line] = []
        layoutManager.enumerateLineFragments(forGlyphRange: layoutManager.glyphRange(for: container)) { frame, _, _, glyphs, _ in
            found.append(Line(glyphs: glyphs, frame: frame))
        }

        self.storage = storage
        self.layoutManager = layoutManager
        lines = found
        if let spokenWord, spokenWord.location >= 0, spokenWord.length > 0, NSMaxRange(spokenWord) <= storage.length {
            let glyph = layoutManager.glyphIndexForCharacter(at: spokenWord.location)
            spokenLine = found.firstIndex { NSLocationInRange(glyph, $0.glyphs) }
        } else {
            spokenLine = nil
        }
    }

    var lastLine: ClosedRange<Int>? {
        lines.indices.last.map { $0...$0 }
    }

    /// The most lines that fit in `height`. These are the latest lines, so
    /// new words stay in view, unless the word being read aloud is above
    /// them; then they start at that word's line.
    func visibleLines(within height: CGFloat) -> ClosedRange<Int>? {
        guard let last = lines.indices.last else { return nil }
        var first = last
        while first > 0, span(first - 1...last) <= height { first -= 1 }
        if let spokenLine, spokenLine < first {
            var end = spokenLine
            while end < last, span(spokenLine...end + 1) <= height { end += 1 }
            return span(spokenLine...end) <= height ? spokenLine...end : nil
        }
        return span(first...last) <= height ? first...last : nil
    }

    /// The height of `range` of lines.
    func span(_ range: ClosedRange<Int>) -> CGFloat {
        lines[range.upperBound].frame.maxY - lines[range.lowerBound].frame.minY
    }

    /// Draws `range` of lines with the first line's top left corner at `origin`.
    func draw(_ range: ClosedRange<Int>, at origin: CGPoint) {
        let first = lines[range.lowerBound]
        let end = NSMaxRange(lines[range.upperBound].glyphs)
        let glyphs = NSRange(location: first.glyphs.location, length: end - first.glyphs.location)
        let shifted = CGPoint(x: origin.x, y: origin.y - first.frame.minY)
        layoutManager.drawBackground(forGlyphRange: glyphs, at: shifted)
        layoutManager.drawGlyphs(forGlyphRange: glyphs, at: shifted)
    }
}
