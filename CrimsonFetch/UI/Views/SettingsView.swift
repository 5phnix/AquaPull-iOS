import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var coordinator: DownloadCoordinator

    var body: some View {
        NavigationStack {
            Form {
                Section("Appearance") {
                    Picker("Theme", selection: $coordinator.selectedTheme) {
                        ForEach(AppTheme.allCases) { theme in
                            Text(theme.rawValue).tag(theme)
                        }
                    }
                }
                Section("Download Engine") {
                    Stepper("Max Connections: \(coordinator.maxThreads)x", value: $coordinator.maxThreads, in: 1...32)
                    Toggle("Background Daemon (nsurlsessiond)", isOn: $coordinator.backgroundDaemonEnabled)
                }
            }
            .navigationTitle("Settings")
        }
    }
}
