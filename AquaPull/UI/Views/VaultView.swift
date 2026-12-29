import SwiftUI
import AVKit
import QuickLook
import ZIPFoundation

struct VaultView: View {
    @EnvironmentObject var coordinator: DownloadCoordinator
    @StateObject private var wifiServer = WiFiTransferServer()
    @State private var localFiles: [URL] = []
    @State private var playingURL: URL?
    @State private var previewURL: URL?
    @State private var zipEntries: [String] = []
    @State private var showZipPeek = false
    @State private var statusMessage = ""

    var body: some View {
        let theme = coordinator.selectedTheme
        NavigationStack {
            List {
                Section("Wi-Fi Transfer") {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(wifiServer.isRunning ? "Server Active on Port \(wifiServer.port)" : "Share Files Over Wi-Fi")
                                .font(.subheadline.bold())
                            Text(wifiServer.isRunning ? "Open \(wifiServer.serverURL) in any browser" : "Access Vault from your PC or Mac")
                                .font(.caption)
                                .foregroundColor(theme.muted)
                        }
                        Spacer()
                        Button(wifiServer.isRunning ? "Stop" : "Start") {
                            wifiServer.toggle()
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(wifiServer.isRunning ? .red : theme.crimson)
                    }
                }

                if !statusMessage.isEmpty {
                    Section {
                        Text(statusMessage)
                            .font(.caption)
                            .foregroundColor(theme.accentGold)
                    }
                }

                Section("On My iPhone / AquaPull (Files.app Synced)") {
                    if localFiles.isEmpty {
                        ForEach(coordinator.items.filter { $0.status == .completed }) { item in
                            HStack {
                                Image(systemName: "doc.fill").foregroundColor(theme.accentGold)
                                VStack(alignment: .leading) {
                                    Text(item.name).font(.subheadline)
                                    Text(item.destinationFolder).font(.caption).foregroundColor(theme.muted)
                                }
                            }
                        }
                    } else {
                        ForEach(localFiles, id: \.self) { fileURL in
                            HStack {
                                Image(systemName: iconName(for: fileURL))
                                    .foregroundColor(theme.accentGold)
                                Text(fileURL.lastPathComponent)
                                    .font(.subheadline)
                                    .lineLimit(1)
                                Spacer()
                                ShareLink(item: fileURL) {
                                    Image(systemName: "square.and.arrow.up")
                                }
                                .buttonStyle(.borderless)
                                if fileURL.pathExtension.lowercased() == "zip" {
                                    Button("Peek") {
                                        peekZip(at: fileURL)
                                    }
                                    .buttonStyle(.bordered)
                                    Button("Extract") {
                                        extractZip(at: fileURL)
                                    }
                                    .buttonStyle(.bordered)
                                } else if isMedia(fileURL) {
                                    Button("Play") {
                                        playingURL = fileURL
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .tint(theme.crimson)
                                } else {
                                    Button("View") {
                                        previewURL = fileURL
                                    }
                                    .buttonStyle(.bordered)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Vault")
            .onAppear(perform: reloadFiles)
            .refreshable { reloadFiles() }
            .sheet(item: $playingURL) { url in
                VideoPlayer(player: AVPlayer(url: url))
                    .ignoresSafeArea()
            }
            .sheet(item: $previewURL) { url in
                QuickLookPreview(url: url)
                    .ignoresSafeArea()
            }
            .sheet(isPresented: $showZipPeek) {
                NavigationStack {
                    List(zipEntries, id: \.self) { entry in
                        Text(entry).font(.caption.monospaced())
                    }
                    .navigationTitle("Archive Contents")
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Done") { showZipPeek = false }
                        }
                    }
                }
            }
        }
    }

    private func reloadFiles() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        localFiles = (try? FileManager.default.contentsOfDirectory(at: docs, includingPropertiesForKeys: nil)) ?? []
    }

    private func peekZip(at zipURL: URL) {
        guard let archive = try? Archive(url: zipURL, accessMode: .read) else {
            statusMessage = "Unable to read archive"
            return
        }
        zipEntries = archive.map { "\($0.path) (\($0.uncompressedSize) B)" }
        showZipPeek = true
    }

    private func extractZip(at zipURL: URL) {
        let destDir = zipURL.deletingPathExtension()
        do {
            try FileManager.default.createDirectory(at: destDir, withIntermediateDirectories: true)
            try FileManager.default.unzipItem(at: zipURL, to: destDir)
            statusMessage = "Extracted to \(destDir.lastPathComponent)/"
            reloadFiles()
        } catch {
            statusMessage = "Extract failed: \(error.localizedDescription)"
        }
    }

    private func isMedia(_ url: URL) -> Bool {
        ["mp4", "mov", "m4v", "mp3", "m4a", "flac", "wav"].contains(url.pathExtension.lowercased())
    }

    private func iconName(for url: URL) -> String {
        if url.pathExtension.lowercased() == "zip" { return "archivebox.fill" }
        if isMedia(url) { return "play.circle.fill" }
        return "doc.fill"
    }
}

private struct QuickLookPreview: UIViewControllerRepresentable {
    let url: URL

    func makeCoordinator() -> Coordinator { Coordinator(url: url) }

    func makeUIViewController(context: Context) -> QLPreviewController {
        let controller = QLPreviewController()
        controller.dataSource = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: QLPreviewController, context: Context) {}

    final class Coordinator: NSObject, QLPreviewControllerDataSource {
        let url: URL
        init(url: URL) { self.url = url }
        func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }
        func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem {
            url as NSURL
        }
    }
}

extension URL: @retroactive Identifiable {
    public var id: String { absoluteString }
}
