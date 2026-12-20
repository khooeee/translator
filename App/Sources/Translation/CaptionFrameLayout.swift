import UIKit

/// Lays out Picture in Picture captions from the bottom up. The newest
/// translation gets room first; older ones fill what is left, cut off at the
/// top rather than dropped. Untranslated speech never takes more than one line.
@MainActor
struct CaptionFrameLayout {
    private static let padding: CGFloat = 24
    private static let rowGap: CGFloat = 12
    private static let pendingGap: CGFloat = 8

    let content: CaptionFrame.Content

    func draw(in bounds: CGRect) {
        let area = bounds.insetBy(dx: Self.padding, dy: Self.padding)
        var captionArea = area
        if let pendingLine = content.pendingLine {
            let top = drawPendingLine(pendingLine, in: area)
            captionArea.size.height = max(0, top - Self.pendingGap - area.minY)
        }
        if content.captions.isEmpty {
            drawEmptyText(in: captionArea)
        } else {
            drawCaptions(in: captionArea)
        }
    }

    /// Draws the newest untranslated words on one line at the bottom of
    /// `area` and returns the line's top.
    private func drawPendingLine(_ words: String, in area: CGRect) -> CGFloat {
        // A long phrase loses its start, so the newest words stay in view.
        let text = CaptionFrameText(words.components(separatedBy: .newlines).joined(separator: " "),
                                    size: 22, weight: .regular, color: TranslationTheme.secondaryText,
                                    width: area.width, lineBreakMode: .byTruncatingHead)
        guard let line = text.lastLine else { return area.maxY }
        let top = area.maxY - text.span(line)
        text.draw(line, at: CGPoint(x: area.minX, y: top))
        return top
    }

    private func drawEmptyText(in area: CGRect) {
        let text = CaptionFrameText(content.emptyText, size: 28, weight: .semibold, color: .white, width: area.width)
        guard let lines = text.visibleLines(within: area.height) else { return }
        text.draw(lines, at: CGPoint(x: area.minX, y: area.midY - text.span(lines) / 2))
    }

    private func drawCaptions(in area: CGRect) {
        var bottom = area.maxY
        for (index, caption) in content.captions.reversed().enumerated() {
            let text = Self.text(for: caption, width: area.width)
            guard let lines = text.visibleLines(within: bottom - area.minY) else { break }
            let top = bottom - text.span(lines)
            if index > 0 {
                TranslationTheme.outline.setFill()
                UIRectFill(CGRect(x: area.minX, y: bottom + Self.rowGap / 2, width: area.width, height: 1))
            }
            if caption.isSpeaking {
                let highlight = CGRect(x: area.minX - Self.padding / 2, y: top - 4,
                                       width: area.width + Self.padding, height: bottom - top + 8)
                TranslationTheme.original.setFill()
                UIBezierPath(roundedRect: highlight, cornerRadius: 8).fill()
            }
            text.draw(lines, at: CGPoint(x: area.minX, y: top))
            bottom = top - Self.rowGap
        }
    }

    private static func text(for caption: CaptionFrame.Caption, width: CGFloat) -> CaptionFrameText {
        caption.isFallback
            ? CaptionFrameText(caption.text, size: 24, weight: .regular, color: TranslationTheme.secondaryText, width: width)
            : CaptionFrameText(caption.text, size: 32, weight: .semibold, color: .white, width: width,
                               spokenWord: caption.spokenWord)
    }
}
