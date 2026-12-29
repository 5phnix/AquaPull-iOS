import Foundation
#if canImport(ActivityKit)
import ActivityKit

@available(iOS 16.2, *)
@MainActor
final class LiveActivityManager {
    static let shared = LiveActivityManager()
    private var currentActivity: Activity<AquaPullActivityAttributes>?

    func sync(items: [DownloadItem]) {
        let active = items.filter { $0.status == .downloading }
        guard !active.isEmpty else {
            endAll()
            return
        }

        let totalSpeedMBs = active.reduce(0.0) { $0 + $1.speedBytesPerSec } / 1_000_000
        let avgProgress = active.map(\.progress).reduce(0.0, +) / Double(active.count)
        let state = AquaPullActivityAttributes.ContentState(
            activeTitle: active.first?.name ?? "AquaPull",
            totalSpeedMBs: totalSpeedMBs,
            overallProgress: avgProgress,
            activeCount: active.count
        )

        if let activity = currentActivity {
            Task { await activity.update(ActivityContent(state: state, staleDate: nil)) }
        } else if ActivityAuthorizationInfo().areActivitiesEnabled {
            let attrs = AquaPullActivityAttributes(sessionID: UUID().uuidString)
            currentActivity = try? Activity.request(
                attributes: attrs,
                content: ActivityContent(state: state, staleDate: nil)
            )
        }
    }

    func endAll() {
        guard let activity = currentActivity else { return }
        Task { await activity.end(nil, dismissalPolicy: .immediate) }
        currentActivity = nil
    }
}
#endif
