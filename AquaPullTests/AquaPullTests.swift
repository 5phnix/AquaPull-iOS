import XCTest
@testable import AquaPull

final class AquaPullTests: XCTestCase {
    func testBatchLinkParserExpandsNumericRange() {
        let expanded = BatchLinkParser.expand("https://example.com/part[01-03].zip")
        XCTAssertEqual(expanded, [
            "https://example.com/part01.zip",
            "https://example.com/part02.zip",
            "https://example.com/part03.zip"
        ])
    }

    func testChecksumVerifierComputesSHA256() async throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("aquapull-test.txt")
        try Data("aquapull".utf8).write(to: tmp)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let hash = try await ChecksumVerifier.sha256Hex(for: tmp)
        XCTAssertEqual(hash.count, 64)
        let ok = try await ChecksumVerifier.verify(fileURL: tmp, expectedSHA256: hash)
        XCTAssertTrue(ok)
    }

    func testHLSVariantParserSortsByBandwidthDescending() async {
        let master = """
        #EXTM3U
        #EXT-X-STREAM-INF:BANDWIDTH=1500000,RESOLUTION=1280x720
        720p/index.m3u8
        #EXT-X-STREAM-INF:BANDWIDTH=5000000,RESOLUTION=1920x1080
        1080p/index.m3u8
        """
        let base = URL(string: "https://cdn.example.com/master.m3u8")!
        let loader = HLSDownloader()
        let variants = await loader.parseVariants(from: master, baseURL: base)
        XCTAssertEqual(variants.count, 2)
        XCTAssertEqual(variants.first?.resolution, "1920x1080")
    }

    func testTorrentMetadataParserExtractsName() {
        let bencode = Data("d8:announce19:http://tracker.test4:name10:Ubuntu.isoe".utf8)
        let meta = TorrentMetadataParser.parse(data: bencode)
        XCTAssertEqual(meta?.name, "Ubuntu.iso")
        XCTAssertEqual(meta?.announceURL, "http://tracker.test")
    }

    func testQueueStoreRoundTrip() {
        let store = QueueStore()
        let sample = DownloadItem(
            id: UUID(),
            name: "test.iso",
            sourceURL: "https://example.com/test.iso",
            type: .http,
            status: .paused,
            totalBytes: 1000,
            downloadedBytes: 500,
            speedBytesPerSec: 0,
            threadCount: 8,
            peerSummary: nil,
            destinationFolder: "Vault",
            segmentProgress: Array(repeating: 0.5, count: 24),
            workers: [],
            logs: ["Saved"],
            backgroundModeLabel: "nsurlsessiond"
        )
        store.save([sample])
        let loaded = store.load()
        XCTAssertEqual(loaded?.first?.name, "test.iso")
        XCTAssertEqual(loaded?.first?.downloadedBytes, 500)
    }
}
