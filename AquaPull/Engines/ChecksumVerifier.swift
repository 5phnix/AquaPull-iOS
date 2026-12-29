import Foundation
import CryptoKit

enum ChecksumVerifier {
    static func sha256Hex(for fileURL: URL) async throws -> String {
        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }

        var hasher = SHA256()
        while let chunk = try handle.read(upToCount: 1_048_576), !chunk.isEmpty {
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    static func verify(fileURL: URL, expectedSHA256: String) async throws -> Bool {
        let actual = try await sha256Hex(for: fileURL)
        return actual.lowercased() == expectedSHA256.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}
