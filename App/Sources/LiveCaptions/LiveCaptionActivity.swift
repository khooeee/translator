import ActivityKit
import Foundation
import os

/// One Live Activity per listening session, even if changing App Language
/// replaces the translation screen or the user dismisses the activity.
@MainActor
final class LiveCaptionActivity {
    typealias State = LiveCaptionAttributes.ContentState

    private static let logger = Logger(subsystem: "InworldTranslator", category: "live-captions")
    private var sender: Task<Void, Never>?
    private var updates: AsyncStream<State>.Continuation?
    private var latest: State?

    nonisolated init() {
        // Only activities from a previous launch can exist at this point.
        let abandoned = Activity<LiveCaptionAttributes>.activities
        Task {
            for activity in abandoned {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
    }

    deinit {
        sender?.cancel()
    }

    func show(_ state: State) {
        guard latest != state else { return }
        let starting = latest == nil
        latest = state
        guard starting else {
            updates?.yield(state)
            return
        }

        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        do {
            let (stream, continuation) = AsyncStream<State>.makeStream(bufferingPolicy: .bufferingNewest(1))
            sender = try Self.start(state, updates: stream)
            updates = continuation
        } catch {
            Self.logger.error("Live captions did not start: \(error.localizedDescription, privacy: .public)")
        }
    }

    func end() {
        sender?.cancel()
        updates?.finish()
        sender = nil
        updates = nil
        latest = nil
    }

    /// Request synchronously while the app is in front. One task owns the
    /// activity and sends only the newest change in each one-second window.
    private nonisolated static func start(_ initial: State, updates: AsyncStream<State>) throws -> Task<Void, Never> {
        let activity = try Activity.request(attributes: LiveCaptionAttributes(), content: content(initial))
        return Task {
            var sent = initial
            var nextUpdate = ContinuousClock.now + .seconds(1)
            var iterator = updates.makeAsyncIterator()
            while !Task.isCancelled {
                try? await Task.sleep(until: nextUpdate, clock: .continuous)
                guard let state = await iterator.next(), !Task.isCancelled else { break }
                guard activity.activityState != .dismissed, activity.activityState != .ended else { return }
                guard state != sent else { continue }
                await activity.update(content(state))
                sent = state
                nextUpdate = .now + .seconds(1)
            }
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }

    private nonisolated static func content(_ state: State) -> ActivityContent<State> {
        // Allow a little longer than the session's five-minute silence timeout.
        ActivityContent(state: state, staleDate: Date(timeIntervalSinceNow: 6 * 60))
    }
}
