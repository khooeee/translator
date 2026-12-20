import ActivityKit
import SwiftUI
import WidgetKit

/// Live captions on the Lock Screen and in the Dynamic Island.
struct LiveCaptionWidget: Widget {
    static let icon = "captions.bubble.fill"

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LiveCaptionAttributes.self) { context in
            LiveCaptionBanner(context: context)
                .activityBackgroundTint(Color(hex: context.state.background))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let state = context.state
            let accent = Color(hex: state.accent)
            let secondary = Color(hex: state.secondaryText)
            let signal = context.isStale ? "clock.badge.exclamationmark" : state.statusSymbol
            let direction: LayoutDirection = state.isRightToLeft ? .rightToLeft : .leftToRight
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: Self.icon).foregroundStyle(accent)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Image(systemName: signal).foregroundStyle(accent)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(state.languages)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(secondary)
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if !context.isStale {
                        if state.caption == nil {
                            Text(state.status).font(.callout).foregroundStyle(secondary)
                        } else {
                            LiveCaptionText(state: state, captionFont: .body.weight(.semibold), captionLines: 2)
                                .environment(\.layoutDirection, direction)
                        }
                    }
                }
            } compactLeading: {
                Image(systemName: Self.icon).foregroundStyle(accent)
                    .accessibilityLabel(Text(state.languages))
            } compactTrailing: {
                Image(systemName: signal).foregroundStyle(accent)
                    .accessibilityLabel(Text(state.status))
                    .accessibilityHidden(context.isStale)
            } minimal: {
                Image(systemName: Self.icon).foregroundStyle(accent)
                    .accessibilityLabel(Text(state.languages))
            }
            .keylineTint(accent)
        }
    }
}
