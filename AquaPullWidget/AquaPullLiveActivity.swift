import SwiftUI
import WidgetKit
#if canImport(ActivityKit)
import ActivityKit

@available(iOS 16.2, *)
struct AquaPullLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AquaPullActivityAttributes.self) { context in
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("💧 \(context.state.activeTitle)")
                        .font(.subheadline.bold())
                        .lineLimit(1)
                    Spacer()
                    Text(String(format: "%.1f MB/s", context.state.totalSpeedMBs))
                        .font(.caption.monospaced())
                        .foregroundColor(.cyan)
                }
                ProgressView(value: context.state.overallProgress)
                    .tint(.cyan)
            }
            .padding()
            .activityBackgroundTint(Color(red: 0.02, green: 0.08, blue: 0.14))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text("💧 \(context.state.activeCount) flowing")
                        .font(.caption.bold())
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(String(format: "%.1f MB/s", context.state.totalSpeedMBs))
                        .font(.caption.monospaced())
                        .foregroundColor(.cyan)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    ProgressView(value: context.state.overallProgress)
                        .tint(.cyan)
                }
            } compactLeading: {
                Text("💧")
            } compactTrailing: {
                Text(String(format: "%.0fM", context.state.totalSpeedMBs))
                    .font(.caption2.monospaced())
                    .foregroundColor(.cyan)
            } minimal: {
                Text("💧")
            }
        }
    }
}

@main
struct AquaPullWidgetBundle: WidgetBundle {
    var body: some Widget {
        AquaPullLiveActivityWidget()
    }
}
#endif
