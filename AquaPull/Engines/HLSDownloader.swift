import Foundation

/// Parses `.m3u8` HLS playlists (master or media), downloads segments concurrently, and merges them.
actor HLSDownloader {
    struct Variant: Identifiable {
        let id = UUID()
        let bandwidth: Int
        let resolution: String
        let url: URL
    }

    func fetchPlaylistText(url: URL) async throws -> String {
        let (data, _) = try await URLSession.shared.data(from: url)
        return String(decoding: data, as: UTF8.self)
    }

    func parseVariants(from masterText: String, baseURL: URL) -> [Variant] {
        let lines = masterText.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }
        var variants: [Variant] = []
        for i in lines.indices where lines[i].hasPrefix("#EXT-X-STREAM-INF:") {
            let info = lines[i]
            let bw = extractInt(key: "BANDWIDTH=", from: info) ?? 0
            let res = extractString(key: "RESOLUTION=", from: info) ?? "Auto"
            if i + 1 < lines.count, let url = URL(string: lines[i + 1], relativeTo: baseURL)?.absoluteURL {
                variants.append(Variant(bandwidth: bw, resolution: res, url: url))
            }
        }
        return variants.sorted { $0.bandwidth > $1.bandwidth }
    }

    func downloadMediaPlaylist(
        playlistURL: URL,
        destination: URL,
        onProgress: @escaping @Sendable (Double) -> Void
    ) async throws {
        let text = try await fetchPlaylistText(url: playlistURL)
        let segmentURLs = text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.hasPrefix("#") }
            .compactMap { URL(string: $0, relativeTo: playlistURL)?.absoluteURL }

        guard !segmentURLs.isEmpty else { throw URLError(.cannotParseResponse) }

        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let total = segmentURLs.count
        var completed = 0
        var orderedFiles = Array<URL?>(repeating: nil, count: total)

        try await withThrowingTaskGroup(of: (Int, URL).self) { group in
            for (idx, segURL) in segmentURLs.enumerated() {
                group.addTask {
                    let (tmp, _) = try await URLSession.shared.download(from: segURL)
                    let out = tempDir.appendingPathComponent("seg-\(idx).ts")
                    try? FileManager.default.removeItem(at: out)
                    try FileManager.default.moveItem(at: tmp, to: out)
                    return (idx, out)
                }
            }
            for try await (idx, out) in group {
                orderedFiles[idx] = out
                completed += 1
                onProgress(Double(completed) / Double(total))
            }
        }

        try? FileManager.default.removeItem(at: destination)
        FileManager.default.createFile(atPath: destination.path, contents: nil)
        let handle = try FileHandle(forWritingTo: destination)
        defer { try? handle.close() }

        for case let fileURL? in orderedFiles {
            let data = try Data(contentsOf: fileURL)
            try handle.write(contentsOf: data)
        }
    }

    private func extractInt(key: String, from line: String) -> Int? {
        guard let r = line.range(of: key) else { return nil }
        let tail = line[r.upperBound...].prefix { $0.isNumber }
        return Int(tail)
    }

    private func extractString(key: String, from line: String) -> String? {
        guard let r = line.range(of: key) else { return nil }
        let tail = line[r.upperBound...].prefix { $0 != "," && $0 != " " }
        return String(tail)
    }
}
