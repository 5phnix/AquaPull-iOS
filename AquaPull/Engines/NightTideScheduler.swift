import Foundation
import BackgroundTasks
import Network
import UIKit

/// Manages the Night-Tide schedule (e.g. 01:00–06:00) with Wi-Fi-only and battery > 20% guards.
final class NightTideScheduler {
    static let shared = NightTideScheduler()
    static let taskIdentifier = "dev.5phnix.aquapull.resume"

    private let monitor = NWPathMonitor()
    private(set) var isOnWiFi = true

    private init() {
        monitor.pathUpdateHandler = { [weak self] path in
            self?.isOnWiFi = path.usesInterfaceType(.wifi)
        }
        monitor.start(queue: DispatchQueue(label: "dev.5phnix.aquapull.net"))
        UIDevice.current.isBatteryMonitoringEnabled = true
    }

    func register(onTrigger: @escaping () -> Void) {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: Self.taskIdentifier, using: nil) { task in
            guard let bgTask = task as? BGProcessingTask else {
                task.setTaskCompleted(success: false)
                return
            }
            if self.canRunNightTide() {
                onTrigger()
            }
            bgTask.setTaskCompleted(success: true)
            self.scheduleNext()
        }
    }

    func scheduleNext() {
        let request = BGProcessingTaskRequest(identifier: Self.taskIdentifier)
        request.requiresNetworkConnectivity = true
        request.requiresExternalPower = false
        request.earliestBeginDate = Calendar.current.date(byAdding: .hour, value: 1, to: Date())
        try? BGTaskScheduler.shared.submit(request)
    }

    func canRunNightTide(wifiOnly: Bool = true, minBattery: Float = 0.20) -> Bool {
        if wifiOnly && !isOnWiFi { return false }
        let level = UIDevice.current.batteryLevel
        if level >= 0 && level < minBattery { return false }
        return true
    }
}
