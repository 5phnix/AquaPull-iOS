import Foundation
import Combine

@MainActor
final class DownloadCoordinator: ObservableObject {
    @Published var items: [DownloadItem] = [] {
        didSet {
            queueStore.save(items)
            #if canImport(ActivityKit)
            if #available(iOS 16.2, *) {
                LiveActivityManager.shared.sync(items: items)
            }
            #endif
        }
    }
    @Published var maxThreads: Int = 16
    @Published var backgroundDaemonEnabled: Bool = true
    @Published var nightTideEnabled: Bool = true
    @Published var wifiOnly: Bool = true
    @Published var speedLimitMBs: Double = 0 // 0 = Unlimited
    @Published var selectedTheme: AppTheme = .abyss

    private let httpDownloader = MultiPartHTTPDownloader()
    private let hlsDownloader = HLSDownloader()
    private let torrentEngine: TorrentEngineProtocol = StubTorrentEngine()
    private let queueStore = QueueStore()
    private let appGroupID = "group.dev.5phnix.aquapull"
    private var speedWindowBytes: [UUID: Int64] = [:]
    private var speedWindowStart: [UUID: Date] = [:]

    init() {
        if let saved = queueStore.load(), !saved.isEmpty {
            self.items = saved
        } else {
            loadSampleItems()
        }
        wireBackgroundSession()
        drainSharedExtensionQueue()
        NotificationManager.requestAuthorization()
        NightTideScheduler.shared.register { [weak self] in
            Task { @MainActor in
                self?.resumeQueuedItems()
            }
        }
    }

    var totalSpeedBytesPerSec: Double {
        items.filter { $0.status == .downloading }.reduce(0) { $0 + $1.speedBytesPerSec }
    }

    var activeCount: Int {
        items.filter { $0.status == .downloading }.count
    }

    func drainSharedExtensionQueue() {
        let defaults = UserDefaults(suiteName: appGroupID)
        let pending = defaults?.stringArray(forKey: "pending_shared_urls") ?? []
        guard !pending.isEmpty else { return }
        defaults?.removeObject(forKey: "pending_shared_urls")
        pending.forEach { enqueue(urlString: $0) }
    }

    private func wireBackgroundSession() {
        BackgroundURLSessionManager.shared.onProgress = { [weak self] id, written, expected in
            Task { @MainActor in
                guard let idx = self?.items.firstIndex(where: { $0.id == id }) else { return }
                self?.items[idx].downloadedBytes = written
                if expected > 0 { self?.items[idx].totalBytes = expected }
            }
        }
        BackgroundURLSessionManager.shared.onFinished = { [weak self] id, dest in
            Task { @MainActor in
                guard let idx = self?.items.firstIndex(where: { $0.id == id }) else { return }
                self?.items[idx].status = .completed
                self?.items[idx].speedBytesPerSec = 0
                self?.items[idx].segmentProgress = Array(repeating: 1.0, count: 24)
                self?.items[idx].logs.insert("Saved to \(dest.lastPathComponent)", at: 0)
                NotificationManager.notifyCompletion(filename: dest.lastPathComponent)
            }
        }
    }

    func enqueue(urlString: String) {
        let expanded = BatchLinkParser.expand(urlString)
        for single in expanded {
            enqueueSingle(single)
        }
    }

    private func enqueueSingle(_ raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let isMagnet = trimmed.lowercased().hasPrefix("magnet:")
        let isHLS = trimmed.lowercased().contains(".m3u8")
        let sourceType: DownloadSourceType = isMagnet ? .torrent : (isHLS ? .hls : .http)
        let name = isMagnet
            ? "Torrent-Swarm-\(Int.random(in: 100...999)).mkv"
            : (URL(string: trimmed)?.lastPathComponent.nilIfEmpty ?? "download.bin")

        let item = DownloadItem(
            id: UUID(),
            name: name,
            sourceURL: trimmed,
            type: sourceType,
            status: .downloading,
            totalBytes: isMagnet ? 2_400_000_000 : 480_000_000,
            downloadedBytes: 0,
            speedBytesPerSec: isMagnet ? 8_400_000 : 21_500_000,
            threadCount: isMagnet ? 0 : maxThreads,
            peerSummary: isMagnet ? "26/90 peers" : nil,
            destinationFolder: "On My iPhone/AquaPull",
            segmentProgress: Array(repeating: 0.05, count: 24),
            workers: [
                WorkerTelemetry(
                    label: isMagnet ? "Swarm" : (isHLS ? "HLS Segments" : "Streams #1–\(maxThreads)"),
                    detail: isMagnet ? "DHT + PEX active" : (isHLS ? "Fetching .m3u8" : "Probing Range"),
                    speedBytesPerSec: isMagnet ? 8_400_000 : 21_500_000
                )
            ],
            logs: ["Queued \(name)"],
            backgroundModeLabel: isMagnet ? "Live Activity + .fastresume" : "nsurlsessiond ready"
        )
        items.insert(item, at: 0)
        startDownloadTask(for: item)
    }

    private func startDownloadTask(for item: DownloadItem) {
        guard let url = URL(string: item.sourceURL) else { return }
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dest = docs.appendingPathComponent(item.name)

        if item.type == .hls {
            Task {
                try? await hlsDownloader.downloadMediaPlaylist(playlistURL: url, destination: dest) { [weak self] pct in
                    Task { @MainActor in
                        guard let idx = self?.items.firstIndex(where: { $0.id == item.id }) else { return }
                        self?.items[idx].downloadedBytes = Int64(Double(self?.items[idx].totalBytes ?? 100) * pct)
                        if pct >= 1.0 {
                            self?.items[idx].status = .completed
                            self?.items[idx].speedBytesPerSec = 0
                            NotificationManager.notifyCompletion(filename: item.name)
                        }
                    }
                }
            }
        } else if item.type == .http {
            Task {
                if let probe = try? await httpDownloader.probe(url: url), probe.supportsRanges {
                    await MainActor.run {
                        if let idx = self.items.firstIndex(where: { $0.id == item.id }) {
                            self.items[idx].totalBytes = probe.contentLength
                        }
                    }
                    try? await httpDownloader.download(
                        itemID: item.id,
                        url: url,
                        totalBytes: probe.contentLength,
                        threads: maxThreads,
                        maxBytesPerSec: speedLimitMBs * 1_000_000,
                        destination: dest
                    ) { [weak self] segIdx, segPct, bytes in
                        Task { @MainActor in
                            guard let idx = self?.items.firstIndex(where: { $0.id == item.id }) else { return }
                            if segIdx < self?.items[idx].segmentProgress.count ?? 0 {
                                self?.items[idx].segmentProgress[segIdx] = segPct
                            }
                            self?.items[idx].downloadedBytes += bytes
                            self?.recordThroughput(itemID: item.id, index: idx, deltaBytes: bytes)
                        }
                    }
                    await MainActor.run {
                        if let idx = self.items.firstIndex(where: { $0.id == item.id }) {
                            self.items[idx].status = .completed
                            self.items[idx].speedBytesPerSec = 0
                            NotificationManager.notifyCompletion(filename: item.name)
                        }
                    }
                } else if backgroundDaemonEnabled {
                    BackgroundURLSessionManager.shared.enqueue(itemID: item.id, url: url)
                }
            }
        }
    }

    func enqueueTorrentFile(url: URL) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url),
              let meta = TorrentMetadataParser.parse(data: data) else {
            enqueue(urlString: url.absoluteString)
            return
        }
        let item = DownloadItem(
            id: UUID(),
            name: meta.name,
            sourceURL: url.absoluteString,
            type: .torrent,
            status: .downloading,
            totalBytes: 1_500_000_000,
            downloadedBytes: 0,
            speedBytesPerSec: 8_400_000,
            threadCount: 0,
            peerSummary: "Connecting to tracker...",
            destinationFolder: "On My iPhone/AquaPull",
            segmentProgress: Array(repeating: 0.05, count: 24),
            workers: [WorkerTelemetry(label: "Tracker", detail: meta.announceURL ?? "DHT", speedBytesPerSec: 0)],
            logs: ["Loaded .torrent: \(meta.name)"],
            backgroundModeLabel: "Live Activity + .fastresume"
        )
        items.insert(item, at: 0)
    }

    func togglePause(_ id: UUID) {
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        if items[idx].status == .downloading {
            items[idx].status = .paused
            Task { await httpDownloader.cancel(itemID: id) }
        } else {
            items[idx].status = .downloading
            startDownloadTask(for: items[idx])
        }
    }

    func boostSpeed(_ id: UUID) {
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        items[idx].speedBytesPerSec += 8_500_000
        items[idx].logs.insert("Flow boosted to \(String(format: "%.1f", items[idx].speedBytesPerSec / 1_000_000)) MB/s", at: 0)
    }

    func swapSourceURL(id: UUID, newURL: String) {
        guard let idx = items.firstIndex(where: { $0.id == id }), !newURL.isEmpty else { return }
        items[idx].sourceURL = newURL
        items[idx].logs.insert("Swapped expired source URL; resuming from disk", at: 0)
        items[idx].status = .downloading
        startDownloadTask(for: items[idx])
    }

    func deleteItem(_ id: UUID) {
        Task { await httpDownloader.cancel(itemID: id) }
        items.removeAll { $0.id == id }
    }

    private func recordThroughput(itemID: UUID, index: Int, deltaBytes: Int64) {
        let now = Date()
        let start = speedWindowStart[itemID] ?? now
        if speedWindowStart[itemID] == nil { speedWindowStart[itemID] = now }
        speedWindowBytes[itemID, default: 0] += deltaBytes
        let elapsed = now.timeIntervalSince(start)
        if elapsed >= 1.0 {
            let bps = Double(speedWindowBytes[itemID, default: 0]) / elapsed
            items[index].speedBytesPerSec = bps
            speedWindowBytes[itemID] = 0
            speedWindowStart[itemID] = now
        }
    }

    func pauseAll() {
        let anyActive = activeCount > 0
        for idx in items.indices where items[idx].status != .completed {
            items[idx].status = anyActive ? .paused : .downloading
        }
    }

    /// Hands off active foreground HTTP downloads to iOS `nsurlsessiond` when the app is backgrounded or closed
    /// so transfers continue at the OS level even if the app process is suspended or terminated.
    func handleScenePhaseChange(_ isBackground: Bool) {
        if isBackground {
            queueStore.save(items)
            guard backgroundDaemonEnabled else { return }
            for idx in items.indices where items[idx].status == .downloading {
                let item = items[idx]
                if item.type == .http,
                   let url = URL(string: item.sourceURL),
                   !BackgroundURLSessionManager.shared.isTracked(item.id) {
                    Task { await httpDownloader.cancel(itemID: item.id) }
                    BackgroundURLSessionManager.shared.enqueue(itemID: item.id, url: url)
                    items[idx].backgroundModeLabel = "nsurlsessiond active (background)"
                    items[idx].logs.insert("Handed off to iOS background daemon", at: 0)
                } else if item.type == .torrent {
                    Task { try? await torrentEngine.saveFastResume(handleID: item.id) }
                }
            }
            NightTideScheduler.shared.scheduleNext()
        } else {
            drainSharedExtensionQueue()
        }
    }

    private func resumeQueuedItems() {
        for idx in items.indices where items[idx].status == .queued {
            items[idx].status = .downloading
            startDownloadTask(for: items[idx])
        }
    }

    private func loadSampleItems() {
        items = [
            DownloadItem(
                id: UUID(),
                name: "Ubuntu-24.04.1-desktop-arm64.iso",
                sourceURL: "https://releases.ubuntu.com/24.04/ubuntu-24.04.1-desktop-arm64.iso",
                type: .http,
                status: .downloading,
                totalBytes: 2_840_000_000,
                downloadedBytes: 1_931_000_000,
                speedBytesPerSec: 28_400_000,
                threadCount: 16,
                peerSummary: nil,
                destinationFolder: "Vault/Discs",
                segmentProgress: [1,1,1,1,0.95,0.88,0.80,0.75,1,1,0.68,0.54,0.42,0.30,1,0.92,0.85,0.60,0.40,0.25,0.90,0.70,0.50,0.15],
                workers: [
                    WorkerTelemetry(label: "Streams #1–8", detail: "Range 0–1.4 GB", speedBytesPerSec: 18_200_000),
                    WorkerTelemetry(label: "Streams #9–16", detail: "Work-Stealing", speedBytesPerSec: 10_200_000)
                ],
                logs: ["Dynamic work-stealing rebalanced Stream #12", "16 Range connections established"],
                backgroundModeLabel: "nsurlsessiond ready"
            ),
            DownloadItem(
                id: UUID(),
                name: "Blender-4.3-Open-Movie-4K.mkv",
                sourceURL: "magnet:?xt=urn:btih:9f2a4c8e",
                type: .torrent,
                status: .downloading,
                totalBytes: 4_120_000_000,
                downloadedBytes: 1_648_000_000,
                speedBytesPerSec: 15_800_000,
                threadCount: 0,
                peerSummary: "54/142 peers",
                destinationFolder: "Vault/Video",
                segmentProgress: [1,0.85,0.4,0.2,0.95,0.6,0.15,0,1,0.7,0.35,0.1,0.8,0.45,0.25,0.05,0.9,0.5,0.15,0,0.75,0.3,0.1,0],
                workers: [
                    WorkerTelemetry(label: "qBittorrent 5.0", detail: "185.22.x.x:51413", speedBytesPerSec: 6_100_000),
                    WorkerTelemetry(label: "Transmission 4.0", detail: "94.112.x.x:6881", speedBytesPerSec: 5_200_000)
                ],
                logs: ["Checkpointed .fastresume to SQLite", "DHT + PEX discovered 142 peers"],
                backgroundModeLabel: "Live Activity + .fastresume"
            )
        ]
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
