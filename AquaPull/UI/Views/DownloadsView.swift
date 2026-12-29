import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct DownloadsView: View {
    @EnvironmentObject var coordinator: DownloadCoordinator
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var selectedItem: DownloadItem?
    @State private var showAddSheet = false
    @State private var urlInput = ""
    @State private var searchText = ""
    @State private var filterMode: FilterMode = .all

    private enum FilterMode: String, CaseIterable {
        case all = "All"
        case flowing = "Flowing"
        case torrents = "Torrents"
        case done = "Done"
    }

    private var filteredItems: [DownloadItem] {
        coordinator.items.filter { item in
            let matchesFilter: Bool = switch filterMode {
            case .all: true
            case .flowing: item.status == .downloading
            case .torrents: item.type == .torrent
            case .done: item.status == .completed
            }
            let matchesSearch = searchText.isEmpty || item.name.localizedCaseInsensitiveContains(searchText)
            return matchesFilter && matchesSearch
        }
    }

    var body: some View {
        let theme = coordinator.selectedTheme
        if sizeClass == .regular {
            NavigationSplitView {
                downloadListContent(theme: theme)
            } detail: {
                if let item = selectedItem ?? coordinator.items.first {
                    DownloadDetailSheet(item: item, theme: theme)
                        .environmentObject(coordinator)
                } else {
                    Text("Select a stream to inspect")
                        .foregroundColor(theme.muted)
                }
            }
        } else {
            NavigationStack {
                downloadListContent(theme: theme)
                    .sheet(item: $selectedItem) { item in
                        DownloadDetailSheet(item: item, theme: theme)
                            .environmentObject(coordinator)
                    }
            }
        }
    }

    @ViewBuilder
    private func downloadListContent(theme: AppTheme) -> some View {
        List {
                // Hydro Flow Header
                Section {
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
                            Text("\(coordinator.activeCount) flowing • \(coordinator.backgroundDaemonEnabled ? "Daemon ON" : "Foreground")")
                                .font(.caption)
                                .foregroundColor(theme.muted)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 6)
                    .listRowBackground(theme.card)
                }

                // Filter Pills
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(FilterMode.allCases, id: \.self) { mode in
                                Button(mode.rawValue) {
                                    filterMode = mode
                                }
                                .font(.caption.bold())
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(filterMode == mode ? theme.crimson : theme.card)
                                .foregroundColor(filterMode == mode ? .white : theme.muted)
                                .cornerRadius(14)
                                .overlay(RoundedRectangle(cornerRadius: 14).stroke(filterMode == mode ? theme.accentGold : theme.border, lineWidth: 1))
                            }
                        }
                    }
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }

                // Liquid Tank Download Cards with Swipe Actions
                Section {
                    if filteredItems.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "drop.circle")
                                .font(.system(size: 40))
                                .foregroundColor(theme.accentGold)
                            Text("No Active Streams")
                                .font(.headline)
                                .foregroundColor(theme.text)
                            Text("Tap + Pour or use the Browser tab to download files.")
                                .font(.caption)
                                .foregroundColor(theme.muted)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 36)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    } else {
                        ForEach(filteredItems) { item in
                        Button {
                            selectedItem = item
                        } label: {
                            DownloadRowCard(item: item, theme: theme) {
                                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                                coordinator.togglePause(item.id)
                            }
                        }
                        .buttonStyle(.plain)
                        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .swipeActions(edge: .leading, allowsFullSwipe: true) {
                            Button {
                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                coordinator.boostSpeed(item.id)
                            } label: {
                                Label("Boost", systemImage: "bolt.fill")
                            }
                            .tint(.cyan)
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                coordinator.deleteItem(item.id)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                            Button {
                                coordinator.togglePause(item.id)
                            } label: {
                                Label(item.status == .downloading ? "Pause" : "Resume",
                                      systemImage: item.status == .downloading ? "pause.fill" : "play.fill")
                            }
                            .tint(.blue)
                        }
                        }
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .contentMargins(.bottom, 24, for: .scrollContent)
            .searchable(text: $searchText, prompt: "Filter streams...")
            .background(theme.background.ignoresSafeArea())
            .navigationTitle("AquaPull")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(coordinator.selectedTheme == .glacier ? "🌊 Ocean" : "❄️ Ice") {
                        coordinator.selectedTheme = (coordinator.selectedTheme == .glacier) ? .abyss : .glacier
                    }
                    .font(.caption.bold())
                    .foregroundColor(theme.accentGold)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("+ Pour") { showAddSheet = true }
                        .foregroundColor(theme.accentGold)
                }
            }
            .sheet(isPresented: $showAddSheet) {
                AddDownloadSheet(urlInput: $urlInput, theme: theme) {
                    coordinator.enqueue(urlString: urlInput)
                    urlInput = ""
                    showAddSheet = false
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
        TimelineView(.animation(paused: item.status != .downloading)) { context in
            let speedFactor = max(1.0, item.speedBytesPerSec / 10_000_000)
            let phase = context.date.timeIntervalSinceReferenceDate * 3.0 * speedFactor

            ZStack(alignment: .bottom) {
                GeometryReader { geo in
                    let fillHeight = geo.size.height * item.progress
                    VStack {
                        Spacer()
                        ZStack(alignment: .top) {
                            if theme == .glacier {
                                LinearGradient(
                                    colors: [Color.white.opacity(0.78), Color.cyan.opacity(0.32)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                                if item.status == .downloading {
                                    GlacierCrystalEdge(phaseOffset: phase)
                                        .fill(Color.white.opacity(0.82))
                                        .frame(height: 10)
                                        .offset(y: -5)
                                }
                            } else {
                                LinearGradient(
                                    colors: [theme.crimsonGlow.opacity(0.32), theme.crimson.opacity(0.52)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                                if item.status == .downloading {
                                    AnimatedWaterWave(phaseOffset: phase)
                                        .fill(theme.accentGold.opacity(0.42))
                                        .frame(height: 10)
                                        .offset(y: -5)
                                }
                            }
                        }
                        .frame(height: fillHeight)
                    }
                }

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
                                Text(item.type == .http ? "\(item.threadCount) streams" : (item.peerSummary ?? "Swarm"))
                                    .font(.caption)
                                    .foregroundColor(theme.muted)
                            }
                        }
                        Spacer()
                        if item.status != .completed {
                            Button(action: onToggle) {
                                Image(systemName: item.status == .downloading ? "pause.fill" : "play.fill")
                                    .padding(8)
                                    .background(theme.background.opacity(0.65))
                                    .cornerRadius(8)
                                    .foregroundColor(theme.text)
                            }
                        }
                    }

                    HStack {
                        Text("\(Int(item.progress * 100))%")
                        Spacer()
                        Text(item.etaFormatted)
                    }
                    .font(.caption.monospaced())
                    .foregroundColor(theme.muted)
                }
                .padding()
            }
            .background(theme.card)
            .cornerRadius(16)
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(item.status == .downloading ? theme.accentGold : theme.border, lineWidth: 1))
            .clipped()
        }
    }
}

private struct AnimatedWaterWave: Shape {
    var phaseOffset: Double

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: rect.height))
        for x in stride(from: 0, through: rect.width, by: 4) {
            let y = sin((x / max(1, rect.width)) * .pi * 4 + phaseOffset) * 3 + rect.height / 2
            path.addLine(to: CGPoint(x: x, y: y))
        }
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.closeSubpath()
        return path
    }
}

private struct GlacierCrystalEdge: Shape {
    var phaseOffset: Double

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: rect.height))
        let step: CGFloat = 14
        var idx = 0
        for x in stride(from: 0, through: rect.width + step, by: step) {
            let peak = (idx % 2 == 0) ? 2.0 : rect.height - 2.0
            let drift = CGFloat(sin(phaseOffset + Double(idx)) * 1.5)
            path.addLine(to: CGPoint(x: x, y: peak + drift))
            idx += 1
        }
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.closeSubpath()
        return path
    }
}

private struct DownloadDetailSheet: View {
    @EnvironmentObject var coordinator: DownloadCoordinator
    let item: DownloadItem
    let theme: AppTheme
    @Environment(\.dismiss) var dismiss

    @State private var vizMode = 0
    @State private var expectedHash = ""
    @State private var hashStatus = ""
    @State private var replacementURL = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Picker("Visualizer", selection: $vizMode) {
                        Text("Tide Ring").tag(0)
                        Text("Waterfall").tag(1)
                        Text("Sonar").tag(2)
                    }
                    .pickerStyle(.segmented)

                    if vizMode == 0 {
                        RoseSegmentRingView(segments: item.segmentProgress, progress: item.progress, theme: theme)
                    } else if vizMode == 1 {
                        StreamWaterfallView(segments: item.segmentProgress, theme: theme)
                    } else {
                        SonarRadarView(theme: theme)
                    }

                    // Telemetry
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

                    // Expired Link Swapper
                    VStack(alignment: .leading, spacing: 8) {
                        Text("SWAP EXPIRED LINK")
                            .font(.caption.bold())
                            .foregroundColor(theme.accentGold)
                        HStack {
                            TextField("Paste fresh mirror URL...", text: $replacementURL)
                                .textInputAutocapitalization(.never)
                                .font(.caption)
                                .padding(8)
                                .background(theme.background)
                                .cornerRadius(8)
                            Button("Swap") {
                                coordinator.swapSourceURL(id: item.id, newURL: replacementURL)
                                replacementURL = ""
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(theme.crimson)
                        }
                    }
                    .padding()
                    .background(theme.card)
                    .cornerRadius(14)

                    // SHA-256 Verifier
                    VStack(alignment: .leading, spacing: 8) {
                        Text("SHA-256 CHECKSUM")
                            .font(.caption.bold())
                            .foregroundColor(theme.accentGold)
                        HStack {
                            TextField("Expected SHA-256 hex...", text: $expectedHash)
                                .textInputAutocapitalization(.never)
                                .font(.caption.monospaced())
                                .padding(8)
                                .background(theme.background)
                                .cornerRadius(8)
                            Button("Verify") {
                                let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                                let fileURL = docs.appendingPathComponent(item.name)
                                Task {
                                    let ok = (try? await ChecksumVerifier.verify(fileURL: fileURL, expectedSHA256: expectedHash)) ?? false
                                    hashStatus = ok ? "✅ Checksum Matched" : "❌ Mismatch / File Missing"
                                }
                            }
                            .buttonStyle(.bordered)
                        }
                        if !hashStatus.isEmpty {
                            Text(hashStatus).font(.caption)
                        }
                    }
                    .padding()
                    .background(theme.card)
                    .cornerRadius(14)
                }
                .padding()
            }
            .background(theme.background.ignoresSafeArea())
            .navigationTitle(item.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } }
            }
        }
    }
}

private struct StreamWaterfallView: View {
    let segments: [Double]
    let theme: AppTheme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(0..<min(8, segments.count), id: \.self) { i in
                HStack(spacing: 8) {
                    Text("S\(i + 1)")
                        .font(.caption.monospaced())
                        .foregroundColor(theme.muted)
                        .frame(width: 26, alignment: .leading)
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(theme.background)
                            Capsule()
                                .fill(LinearGradient(colors: [theme.crimson, theme.crimsonGlow], startPoint: .leading, endPoint: .trailing))
                                .frame(width: geo.size.width * segments[i])
                        }
                    }
                    .frame(height: 8)
                    Text("\(Int(segments[i] * 100))%")
                        .font(.caption.monospaced())
                        .frame(width: 36, alignment: .trailing)
                }
            }
        }
        .padding()
        .background(theme.card)
        .cornerRadius(14)
    }
}

private struct SonarRadarView: View {
    let theme: AppTheme

    var body: some View {
        ZStack {
            Circle().stroke(theme.border, lineWidth: 1).frame(width: 180, height: 180)
            Circle().stroke(theme.border, style: StrokeStyle(lineWidth: 1, dash: [4])).frame(width: 120, height: 120)
            Circle().stroke(theme.border, style: StrokeStyle(lineWidth: 1, dash: [4])).frame(width: 60, height: 60)
            Circle().fill(theme.accentGold).frame(width: 10, height: 10)
            Circle().fill(theme.crimsonGlow).frame(width: 8, height: 8).offset(x: -44, y: -38)
            Circle().fill(theme.crimsonGlow).frame(width: 8, height: 8).offset(x: 48, y: -30)
            Circle().fill(theme.crimsonGlow).frame(width: 8, height: 8).offset(x: 34, y: 46)
        }
        .frame(height: 200)
    }
}

private struct AddDownloadSheet: View {
    @EnvironmentObject var coordinator: DownloadCoordinator
    @Binding var urlInput: String
    let theme: AppTheme
    let onSubmit: () -> Void
    @Environment(\.dismiss) var dismiss
    @State private var showTorrentPicker = false

    var body: some View {
        NavigationStack {
            Form {
                Section("URL, Magnet, or Batch (e.g. part[01-05].zip)") {
                    TextField("https://... or magnet:?xt=...", text: $urlInput, axis: .vertical)
                        .lineLimit(3...6)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                Section("Local Torrent File") {
                    Button {
                        showTorrentPicker = true
                    } label: {
                        Label("Pick .torrent from Files", systemImage: "doc.badge.plus")
                    }
                }
            }
            .navigationTitle("Pour Link")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Start", action: onSubmit) }
            }
            .fileImporter(
                isPresented: $showTorrentPicker,
                allowedContentTypes: [UTType(filenameExtension: "torrent") ?? .data],
                allowsMultipleSelection: false
            ) { result in
                if case .success(let urls) = result, let first = urls.first {
                    coordinator.enqueueTorrentFile(url: first)
                    dismiss()
                }
            }
        }
    }
}
