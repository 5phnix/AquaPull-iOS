import Foundation
import CommonCrypto

/// Parses `.m3u8` HLS playlists (master variants & media segments), supports AES-128 key decryption, and merges segments.
actor HLSDownloader {
    private static let fastSession: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.httpMaximumConnectionsPerHost = 32
        config.multipathServiceType = .handover
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.urlCache = nil
        return URLSession(configuration: config)
    }()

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
        let lines = text.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }

        // Check for AES-128 key URI
        var aesKeyData: Data?
        if let keyLine = lines.first(where: { $0.hasPrefix("#EXT-X-KEY:METHOD=AES-128") }),
           let uriStart = keyLine.range(of: "URI=\""),
           let uriEnd = keyLine[uriStart.upperBound...].firstIndex(of: "\"") {
            let keyPath = String(keyLine[uriStart.upperBound..<uriEnd])
            if let keyURL = URL(string: keyPath, relativeTo: playlistURL)?.absoluteURL {
                aesKeyData = try? await URLSession.shared.data(from: keyURL).0
            }
        }

        let segmentURLs = lines
            .filter { !$0.isEmpty && !$0.hasPrefix("#") }
            .compactMap { URL(string: $0, relativeTo: playlistURL)?.absoluteURL }

        guard !segmentURLs.isEmpty else { throw URLError(.cannotParseResponse) }

        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let total = segmentURLs.count
        var completed = 0
        var orderedFiles = Array<URL?>(repeating: nil, count: total)
        let keyCopy = aesKeyData

        try await withThrowingTaskGroup(of: (Int, URL).self) { group in
            for (idx, segURL) in segmentURLs.enumerated() {
                group.addTask {
                    let (raw, _) = try await Self.fastSession.data(from: segURL)
                    let finalData = keyCopy.flatMap { Self.decryptAES128(data: raw, key: $0, sequenceIndex: idx) } ?? raw
                    let out = tempDir.appendingPathComponent("seg-\(idx).ts")
                    try finalData.write(to: out)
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

    private static func decryptAES128(data: Data, key: Data, sequenceIndex: Int) -> Data? {
        guard key.count == kCCKeySizeAES128 else { return nil }
        var iv = Data(count: kCCBlockSizeAES128)
        var seq = UInt64(sequenceIndex).bigEndian
        iv.replaceSubrange(8..<16, with: Data(bytes: &seq, count: 8))

        var outBytes = Data(count: data.count + kCCBlockSizeAES128)
        let outCount = outBytes.count
        var numBytesDecrypted: size_t = 0
        let status = outBytes.withUnsafeMutableBytes { outPtr in
            data.withUnsafeBytes { inPtr in
                key.withUnsafeBytes { keyPtr in
                    iv.withUnsafeBytes { ivPtr in
                        CCCrypt(
                            CCOperation(kCCDecrypt),
                            CCAlgorithm(kCCAlgorithmAES),
                            CCOptions(kCCOptionPKCS7Padding),
                            keyPtr.baseAddress, kCCKeySizeAES128,
                            ivPtr.baseAddress,
                            inPtr.baseAddress, data.count,
                            outPtr.baseAddress, outCount,
                            &numBytesDecrypted
                        )
                    }
                }
            }
        }
        guard status == kCCSuccess else { return nil }
        outBytes.count = numBytesDecrypted
        return outBytes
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
