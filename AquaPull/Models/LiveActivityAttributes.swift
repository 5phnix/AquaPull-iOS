import Foundation
#if canImport(ActivityKit)
import ActivityKit

@available(iOS 16.2, *)
struct AquaPullActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var activeTitle: String
        var totalSpeedMBs: Double
        var overallProgress: Double
        var activeCount: Int
    }

    var sessionID: String
}
#endif
