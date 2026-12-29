import Foundation

/// Probes `Accept-Ranges` via HEAD and downloads files using N concurrent HTTP `Range` chunks,
/// persisting partial chunk files in Application Support so paused/interrupted downloads resume cleanly.
actor MultiPartHTTPDownloader {
    struct ProbeResult {
        let contentLength: Int64
        let supportsRanges: Bool
    }

    private var activeTasks: [UUID: Task<Void, Never>] = [:]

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

    func cancel(itemID: UUID) {
        activeTasks[itemID]?.cancel()
        activeTasks[itemID] = nil
    }

    func download(
        itemID: UUID,
        url: URL,
        totalBytes: Int64,
        threads: Int,
        destination: URL,
        onSegmentProgress: @escaping @Sendable (Int, Double, Int64) -> Void
    ) async throws {
        let count = max(1, min(threads, 24))
        let chunkSize = totalBytes / Int64(count)
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let resumeDir = appSupport.appendingPathComponent("Chunks/\(itemID.uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: resumeDir, withIntermediateDirectories: true)

        let partURLs: [URL] = try await withThrowingTaskGroup(of: (Int, URL).self) { group in
            for idx in 0..<count {
                let start = Int64(idx) * chunkSize
                let end = (idx == count - 1) ? (totalBytes - 1) : (start + chunkSize - 1)
                let expectedLen = end - start + 1
                let partURL = resumeDir.appendingPathComponent("part-\(idx).tmp")

                group.addTask {
                    try Task.checkCancellation()
                    let existingSize = (try? FileManager.default.attributesOfItem(atPath: partURL.path)[.size] as? Int64) ?? 0
                    if existingSize >= expectedLen {
                        onSegmentProgress(idx, 1.0, expectedLen)
                        return (idx, partURL)
                    }

                    let resumeStart = start + existingSize
                    var req = URLRequest(url: url)
                    req.setValue("bytes=\(resumeStart)-\(end)", forHTTPHeaderField: "Range")
                    let (tempFile, response) = try await URLSession.shared.download(for: req)
                    guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                        throw URLError(.badServerResponse)
                    }

                    if existingSize > 0, FileManager.default.fileExists(atPath: partURL.path) {
                        let outHandle = try FileHandle(forWritingTo: partURL)
                        try outHandle.seekToEnd()
                        let delta = try Data(contentsOf: tempFile)
                        try outHandle.write(contentsOf: delta)
                        try outHandle.close()
                        try? FileManager.default.removeItem(at: tempFile)
                    } else {
                        try? FileManager.default.removeItem(at: partURL)
                        try FileManager.default.moveItem(at: tempFile, to: partURL)
                    }

                    onSegmentProgress(idx, 1.0, expectedLen)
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
        try? FileManager.default.removeItem(at: resumeDir)
    }
}
