import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var coordinator: DownloadCoordinator

    var body: some View {
        let theme = coordinator.selectedTheme
        NavigationStack {
            Form {
                Section("Appearance") {
                    Picker("Theme", selection: $coordinator.selectedTheme) {
                        ForEach(AppTheme.allCases) { t in
                            Text(t.rawValue).tag(t)
                        }
                    }
                }

                Section("Download Engine") {
                    Stepper("Max Streams: \(coordinator.maxThreads)x", value: $coordinator.maxThreads, in: 1...32)
                    VStack(alignment: .leading) {
                        HStack {
                            Text("Speed Limit")
                            Spacer()
                            Text(coordinator.speedLimitMBs == 0 ? "Unlimited" : String(format: "%.0f MB/s", coordinator.speedLimitMBs))
                                .foregroundColor(theme.accentGold)
                        }
                        Slider(value: $coordinator.speedLimitMBs, in: 0...50, step: 1)
                    }
                    Toggle("Background Daemon (nsurlsessiond)", isOn: $coordinator.backgroundDaemonEnabled)
                }

                Section("High-Tide Nightly Scheduler") {
                    VStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .stroke(theme.border, lineWidth: 10)
                                .frame(width: 130, height: 130)
                            Circle()
                                .trim(from: 0.04, to: 0.25)
                                .stroke(theme.accentGold, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                                .frame(width: 130, height: 130)
                            VStack(spacing: 2) {
                                Text("01:00–06:00")
                                    .font(.caption.bold())
                                Text("Wi-Fi • >20% Bat")
                                    .font(.caption2)
                                    .foregroundColor(theme.muted)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)

                        Toggle("Enable Night-Tide Window", isOn: $coordinator.nightTideEnabled)
                        Toggle("Wi-Fi Only Transfers", isOn: $coordinator.wifiOnly)
                    }
                }
            }
            .navigationTitle("Tide & Settings")
        }
    }
}
