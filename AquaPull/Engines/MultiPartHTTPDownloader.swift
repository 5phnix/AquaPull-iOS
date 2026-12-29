import Foundation

/// Probes `Accept-Ranges` via HEAD and downloads files using N concurrent HTTP `Range` chunks,
/// reporting per-segment progress and merging completed chunks to the destination URL.
actor MultiPartHTTPDownloader {
    struct ProbeResult {
        let contentLength: Int64
        let supportsRanges: Bool
    }

    func probe(url: URL) async throws -> ProbeResult {
        var req = URLRequest(url: url)
        req.httpMethod = "HEAD"
        let (_, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            return ProbeResult(contentLength: -1, supportsRanges: false)
        }
        let length = http.expectedContentLength
        let acceptRanges = (http.value(forHTTPHeaderField: "Accept-Ranges") ?? "").lowercased()
        return ProbeResult(contentLength: length, supportsRanges: acceptRanges.contains("bytes") && length > 0)
    }

    func download(
        url: URL,
        totalBytes: Int64,
        threads: Int,
        destination: URL,
        onSegmentProgress: @escaping @Sendable (Int, Double, Int64) -> Void
    ) async throws {
        let count = max(1, min(threads, 24))
        let chunkSize = totalBytes / Int64(count)
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let partURLs: [URL] = try await withThrowingTaskGroup(of: (Int, URL).self) { group in
            for idx in 0..<count {
                let start = Int64(idx) * chunkSize
                let end = (idx == count - 1) ? (totalBytes - 1) : (start + chunkSize - 1)
                let partURL = tempDir.appendingPathComponent("part-\(idx).tmp")

                group.addTask {
                    var req = URLRequest(url: url)
                    req.setValue("bytes=\(start)-\(end)", forHTTPHeaderField: "Range")
                    let (tempFile, response) = try await URLSession.shared.download(for: req)
                    guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                        throw URLError(.badServerResponse)
                    }
                    try? FileManager.default.removeItem(at: partURL)
                    try FileManager.default.moveItem(at: tempFile, to: partURL)
                    let written = (end - start + 1)
                    onSegmentProgress(idx, 1.0, written)
                    return (idx, partURL)
                }
            }

            var collected = [(Int, URL)]()
            for try await pair in group {
                collected.append(pair)
            }
            return collected.sorted { $0.0 < $1.0 }.map(\.1)
        }

        // Merge chunks sequentially into final destination
        try? FileManager.default.removeItem(at: destination)
        FileManager.default.createFile(atPath: destination.path, contents: nil)
        let handle = try FileHandle(forWritingTo: destination)
        defer { try? handle.close() }

        for partURL in partURLs {
            let data = try Data(contentsOf: partURL)
            try handle.write(contentsOf: data)
        }
    }
}
