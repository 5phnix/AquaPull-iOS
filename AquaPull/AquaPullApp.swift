import SwiftUI

@main
struct AquaPullApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var coordinator = DownloadCoordinator()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(coordinator)
                .onOpenURL { url in
                    coordinator.enqueue(urlString: url.absoluteString)
                }
                .onChange(of: scenePhase) { _, newPhase in
                    coordinator.handleScenePhaseChange(newPhase == .background)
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
