import Foundation

/// Abstraction over a native BitTorrent backend (e.g., `libtorrent-rasterbar` XCFramework or Rust `librqbit` via UniFFI).
protocol TorrentEngineProtocol {
    func startMagnet(_ magnetURI: String, saveDirectory: URL) async throws -> UUID
    func pause(handleID: UUID) async
    func resume(handleID: UUID) async
    func saveFastResume(handleID: UUID) async throws
}

/// Persists `.fastresume` checkpoints to Application Support so torrents resume immediately after app termination.
final class FastResumeStore {
    private let baseDir: URL

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        self.baseDir = appSupport.appendingPathComponent("FastResume", isDirectory: true)
        try? FileManager.default.createDirectory(at: baseDir, withIntermediateDirectories: true)
    }

    func save(data: Data, for id: UUID) throws {
        let url = baseDir.appendingPathComponent("\(id.uuidString).fastresume")
        try data.write(to: url, options: .atomic)
    }

    func load(for id: UUID) -> Data? {
        let url = baseDir.appendingPathComponent("\(id.uuidString).fastresume")
        return try? Data(contentsOf: url)
    }
}

/// Default stub bridge; swap with `LibtorrentBridge` or `LibrqbitBridge` when linking native XCFrameworks.
final class StubTorrentEngine: TorrentEngineProtocol {
    private let store = FastResumeStore()

    func startMagnet(_ magnetURI: String, saveDirectory: URL) async throws -> UUID {
        UUID()
    }

    func pause(handleID: UUID) async {
        try? await saveFastResume(handleID: handleID)
    }

    func resume(handleID: UUID) async {
        _ = store.load(for: handleID)
    }

    func saveFastResume(handleID: UUID) async throws {
        try store.save(data: Data("fastresume-checkpoint".utf8), for: handleID)
    }
}
