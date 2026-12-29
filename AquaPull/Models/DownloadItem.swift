import Foundation

enum DownloadSourceType: String, Codable {
    case http = "HTTP"
    case torrent = "TORRENT"
    case hls = "HLS"
}

enum DownloadStatus: String, Codable {
    case downloading
    case paused
    case queued
    case completed
    case failed
}

struct WorkerTelemetry: Identifiable, Codable {
    let id: UUID
    var label: String
    var detail: String
    var speedBytesPerSec: Double

    init(id: UUID = UUID(), label: String, detail: String, speedBytesPerSec: Double) {
        self.id = id
        self.label = label
        self.detail = detail
        self.speedBytesPerSec = speedBytesPerSec
    }
}

struct DownloadItem: Identifiable, Codable {
    let id: UUID
    var name: String
    var sourceURL: String
    var type: DownloadSourceType
    var status: DownloadStatus
    var totalBytes: Int64
    var downloadedBytes: Int64
    var speedBytesPerSec: Double
    var threadCount: Int
    var peerSummary: String?
    var destinationFolder: String
    var segmentProgress: [Double] // 24 normalized 0.0...1.0 segments for Rose Visualizer
    var workers: [WorkerTelemetry]
    var logs: [String]
    var backgroundModeLabel: String

    var progress: Double {
        guard totalBytes > 0 else { return 0 }
        return min(1.0, Double(downloadedBytes) / Double(totalBytes))
    }

    var etaFormatted: String {
        guard speedBytesPerSec > 0, totalBytes > downloadedBytes else {
            return status == .completed ? "Completed" : status.rawValue.capitalized
        }
        let remaining = Double(totalBytes - downloadedBytes) / speedBytesPerSec
        let mins = Int(remaining) / 60
        let secs = Int(remaining) % 60
        return mins > 0 ? "\(mins)m \(secs)s" : "\(secs)s left"
    }
}
