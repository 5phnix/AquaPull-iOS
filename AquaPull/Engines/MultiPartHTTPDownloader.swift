import Foundation

/// Probes `Accept-Ranges` via HEAD and streams HTTP `Range` chunks byte-by-byte via `URLSession.bytes(for:)`,
/// reporting smooth live progress every ~250ms and persisting partial chunk files for resume.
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
        maxBytesPerSec: Double = 0,
        destination: URL,
        onSegmentProgress: @escaping @Sendable (Int, Double, Int64) -> Void
    ) async throws {
        let count = max(1, min(threads, 24))
        let perChunkLimit = maxBytesPerSec > 0 ? (maxBytesPerSec / Double(count)) : 0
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
                    var existingSize = (try? FileManager.default.attributesOfItem(atPath: partURL.path)[.size] as? Int64) ?? 0
                    if existingSize >= expectedLen {
                        onSegmentProgress(idx, 1.0, 0)
                        return (idx, partURL)
                    }

                    if !FileManager.default.fileExists(atPath: partURL.path) {
                        FileManager.default.createFile(atPath: partURL.path, contents: nil)
                    }

                    let outHandle = try FileHandle(forWritingTo: partURL)
                    defer { try? outHandle.close() }
                    try outHandle.seekToEnd()

                    var req = URLRequest(url: url)
                    req.setValue("bytes=\(start + existingSize)-\(end)", forHTTPHeaderField: "Range")
                    let (bytes, response) = try await URLSession.shared.bytes(for: req)
                    guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                        throw URLError(.badServerResponse)
                    }

                    var buffer = Data()
                    buffer.reserveCapacity(65_536)
                    var lastReport = Date()
                    var windowStart = Date()
                    var windowBytes: Int64 = 0
                    var unreportedBytes: Int64 = 0

                    for try await byte in bytes {
                        try Task.checkCancellation()
                        buffer.append(byte)
                        if buffer.count >= 65_536 {
                            try outHandle.write(contentsOf: buffer)
                            existingSize += Int64(buffer.count)
                            unreportedBytes += Int64(buffer.count)
                            windowBytes += Int64(buffer.count)
                            buffer.removeAll(keepingCapacity: true)

                            if perChunkLimit > 0 {
                                let expectedSec = Double(windowBytes) / perChunkLimit
                                let actualSec = Date().timeIntervalSince(windowStart)
                                if expectedSec > actualSec {
                                    let delayNs = UInt64((expectedSec - actualSec) * 1_000_000_000)
                                    try? await Task.sleep(nanoseconds: min(delayNs, 500_000_000))
                                }
                                if Date().timeIntervalSince(windowStart) >= 1.0 {
                                    windowStart = Date()
                                    windowBytes = 0
                                }
                            }

                            if Date().timeIntervalSince(lastReport) >= 0.25 {
                                let frac = min(1.0, Double(existingSize) / Double(expectedLen))
                                onSegmentProgress(idx, frac, unreportedBytes)
                                unreportedBytes = 0
                                lastReport = Date()
                            }
                        }
                    }

                    if !buffer.isEmpty {
                        try outHandle.write(contentsOf: buffer)
                        existingSize += Int64(buffer.count)
                        unreportedBytes += Int64(buffer.count)
                    }
                    onSegmentProgress(idx, 1.0, unreportedBytes)
                    return (idx, partURL)
                }
            }

            var collected = [(Int, URL)]()
            for try await pair in group {
                collected.append(pair)
            }
            return collected.sorted { $0.0 < $1.0 }.map(\.1)
        }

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
