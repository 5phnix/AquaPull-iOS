import SwiftUI

@main
struct CrimsonFetchApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var coordinator = DownloadCoordinator()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(coordinator)
                .onOpenURL { url in
                    coordinator.enqueue(urlString: url.absoluteString)
                }
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, handleEventsForBackgroundURLSession identifier: String, completionHandler: @escaping () -> Void) {
        if identifier == BackgroundURLSessionManager.sessionIdentifier {
            BackgroundURLSessionManager.shared.backgroundCompletionHandler = completionHandler
        }
    }
}
