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

                Section("About AquaPull") {
                    HStack(spacing: 12) {
                        Image(systemName: "drop.fill")
                            .font(.title2)
                            .foregroundColor(theme.accentGold)
                            .frame(width: 44, height: 44)
                            .background(theme.card)
                            .cornerRadius(12)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("AquaPull iOS")
                                .font(.headline)
                            Text("Version 0.1.0 • Multi-Part HTTP, HLS & Torrent")
                                .font(.caption)
                                .foregroundColor(theme.muted)
                        }
                    }
                    Link("GitHub Repository", destination: URL(string: "https://github.com/5phnix/AquaPull-iOS")!)
                    Text("Engines: URLSession Background Daemon, Parallel Range Chunks, HLS AES-128, FastResume Store.")
                        .font(.caption)
                        .foregroundColor(theme.muted)
                }
            }
            .navigationTitle("Tide & Settings")
        }
    }
}
