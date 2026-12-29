import Foundation

/// Probes `Accept-Ranges` via HEAD and splits HTTP/HTTPS downloads into N parallel Range requests.
/// Falls back to `BackgroundURLSessionManager` when the app moves to the background.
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
}
