import SwiftUI

/// The newest caption, large, with what was said beneath it.
struct LiveCaptionText: View {
    let state: LiveCaptionAttributes.ContentState
    let captionFont: Font
    let captionLines: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let caption = state.caption {
                Text(caption)
                    .font(captionFont)
                    .foregroundStyle(.white)
                    .lineLimit(captionLines)
                    .minimumScaleFactor(0.75)
            }
            if let original = state.original {
                Text(original)
                    .font(.footnote)
                    .foregroundStyle(Color(hex: state.secondaryText))
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .privacySensitive()
    }
}
