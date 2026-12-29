import SwiftUI

struct ContentView: View {
    @EnvironmentObject var coordinator: DownloadCoordinator
    @State private var showSplash = true

    var body: some View {
        let theme = coordinator.selectedTheme
        ZStack {
            TabView {
                DownloadsView()
                    .tabItem { Label("Flow", systemImage: "drop.fill") }
                BrowserSnifferView()
                    .tabItem { Label("Browser", systemImage: "safari.fill") }
                VaultView()
                    .tabItem { Label("Vault", systemImage: "folder.fill") }
                SettingsView()
                    .tabItem { Label("Tide", systemImage: "gearshape.fill") }
            }
            .tint(theme.crimsonGlow)

            if showSplash {
                LaunchSplashView(theme: theme)
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.7) {
                withAnimation(.easeOut(duration: 0.45)) {
                    showSplash = false
                }
            }
        }
    }
}
