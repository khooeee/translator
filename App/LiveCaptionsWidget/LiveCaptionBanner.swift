import ActivityKit
import SwiftUI
import WidgetKit

/// The Lock Screen banner: languages and status above the newest caption.
struct LiveCaptionBanner: View {
    let context: ActivityViewContext<LiveCaptionAttributes>

    var body: some View {
        let state = context.state
        let secondary = Color(hex: state.secondaryText)
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Label(state.languages, systemImage: LiveCaptionWidget.icon)
                    .foregroundStyle(Color(hex: state.accent))
                    .layoutPriority(1)
                Spacer(minLength: 0)
                if context.isStale {
                    Image(systemName: "clock.badge.exclamationmark")
                } else {
                    Label(state.status, systemImage: state.statusSymbol)
                }
            }
            .foregroundStyle(secondary)
            .font(.caption.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            if !context.isStale, state.caption != nil {
                LiveCaptionText(state: state, captionFont: .title3.weight(.semibold), captionLines: 3)
            }
        }
        .padding(16)
        .environment(\.layoutDirection, state.isRightToLeft ? .rightToLeft : .leftToRight)
    }
}
