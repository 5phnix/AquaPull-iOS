import SwiftUI

struct DownloadsView: View {
    @EnvironmentObject var coordinator: DownloadCoordinator
    @State private var selectedItem: DownloadItem?
    @State private var showAddSheet = false
    @State private var urlInput = ""

    var body: some View {
        let theme = coordinator.selectedTheme
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    // Blood Orb + Speed Header
                    HStack(spacing: 14) {
                        BloodOrbGaugeView(progress: averageProgress, theme: theme)
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .firstTextBaseline, spacing: 4) {
                                Text(String(format: "%.1f", coordinator.totalSpeedBytesPerSec / 1_000_000))
                                    .font(.title.bold())
                                    .foregroundColor(theme.text)
                                Text("MB/s")
                                    .font(.caption)
                                    .foregroundColor(theme.muted)
                            }
                            Text("\(coordinator.activeCount) active • \(coordinator.backgroundDaemonEnabled ? "Daemon ON" : "Foreground")")
                                .font(.caption)
                                .foregroundColor(theme.muted)
                        }
                        Spacer()
                    }
                    .padding()
                    .background(theme.card)
                    .cornerRadius(16)
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(theme.border, lineWidth: 1))

                    // Download Cards
                    ForEach(coordinator.items) { item in
                        Button {
                            selectedItem = item
                        } label: {
                            DownloadRowCard(item: item, theme: theme) {
                                coordinator.togglePause(item.id)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding()
            }
            .background(theme.background.ignoresSafeArea())
            .navigationTitle("Downloads")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("+ Add") { showAddSheet = true }
                        .foregroundColor(theme.accentGold)
                }
            }
            .sheet(item: $selectedItem) { item in
                DownloadDetailSheet(item: item, theme: theme)
            }
            .sheet(isPresented: $showAddSheet) {
                AddDownloadSheet(urlInput: $urlInput, theme: theme) {
                    coordinator.enqueue(urlString: urlInput)
                    urlInput = ""
                    showAddSheet = false
                }
            }
        }
    }

    private var averageProgress: Double {
        guard !coordinator.items.isEmpty else { return 0 }
        return coordinator.items.map(\.progress).reduce(0, +) / Double(coordinator.items.count)
    }
}

private struct DownloadRowCard: View {
    let item: DownloadItem
    let theme: AppTheme
    let onToggle: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.name)
                        .font(.subheadline.bold())
                        .foregroundColor(theme.text)
                        .lineLimit(1)
                    HStack(spacing: 6) {
                        Text(item.type.rawValue)
                            .font(.caption2.monospaced())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .overlay(RoundedRectangle(cornerRadius: 4).stroke(theme.border, lineWidth: 1))
                            .foregroundColor(theme.accentGold)
                        Text(item.type == .http ? "\(item.threadCount) threads" : (item.peerSummary ?? "Swarm"))
                            .font(.caption)
                            .foregroundColor(theme.muted)
                    }
                }
                Spacer()
                if item.status != .completed {
                    Button(action: onToggle) {
                        Image(systemName: item.status == .downloading ? "pause.fill" : "play.fill")
                            .padding(8)
                            .background(theme.background)
                            .cornerRadius(8)
                            .foregroundColor(theme.text)
                    }
                }
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(theme.background)
                    Capsule()
                        .fill(LinearGradient(colors: [theme.crimson, theme.crimsonGlow], startPoint: .leading, endPoint: .trailing))
                        .frame(width: geo.size.width * item.progress)
                }
            }
            .frame(height: 7)

            HStack {
                Text("\(Int(item.progress * 100))%")
                Spacer()
                Text(item.etaFormatted)
            }
            .font(.caption.monospaced())
            .foregroundColor(theme.muted)
        }
        .padding()
        .background(theme.card)
        .cornerRadius(16)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(theme.border, lineWidth: 1))
    }
}

private struct DownloadDetailSheet: View {
    let item: DownloadItem
    let theme: AppTheme
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    RoseSegmentRingView(segments: item.segmentProgress, progress: item.progress, theme: theme)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("TELEMETRY")
                            .font(.caption.bold())
                            .foregroundColor(theme.accentGold)
                        ForEach(item.workers) { w in
                            HStack {
                                Text(w.label).foregroundColor(theme.text)
                                Spacer()
                                Text(w.detail).foregroundColor(theme.muted)
                                Text(String(format: "%.1f MB/s", w.speedBytesPerSec / 1_000_000))
                                    .foregroundColor(theme.accentGold)
                            }
                            .font(.caption.monospaced())
                        }
                    }
                    .padding()
                    .background(theme.card)
                    .cornerRadius(14)
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(theme.border, lineWidth: 1))
                }
                .padding()
            }
            .background(theme.background.ignoresSafeArea())
            .navigationTitle(item.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

private struct AddDownloadSheet: View {
    @Binding var urlInput: String
    let theme: AppTheme
    let onSubmit: () -> Void
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("URL or Magnet Link") {
                    TextField("https://... or magnet:?xt=...", text: $urlInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
            }
            .navigationTitle("Add Download")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Start", action: onSubmit) }
            }
        }
    }
}
