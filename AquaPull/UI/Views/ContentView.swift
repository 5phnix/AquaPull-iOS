import SwiftUI

struct ContentView: View {
    @EnvironmentObject var coordinator: DownloadCoordinator

    var body: some View {
        let theme = coordinator.selectedTheme
        TabView {
            DownloadsView()
                .tabItem { Label("Downloads", systemImage: "arrow.down.circle.fill") }
            BrowserSnifferView()
                .tabItem { Label("Browser", systemImage: "safari.fill") }
            VaultView()
                .tabItem { Label("Vault", systemImage: "folder.fill") }
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
        }
        .tint(theme.crimsonGlow)
    }
}
