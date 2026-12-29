import Foundation

/// Lightweight `.torrent` bencode parser to extract display name and tracker URLs before passing to a native engine.
enum TorrentMetadataParser {
    struct Metadata {
        let name: String
        let announceURL: String?
    }

    static func parse(data: Data) -> Metadata? {
        guard let text = String(data: data, encoding: .isoLatin1) else { return nil }
        let name = extractBencodeString(key: "4:name", in: text) ?? "Torrent Download"
        let announce = extractBencodeString(key: "8:announce", in: text)
        return Metadata(name: name, announceURL: announce)
    }

    private static func extractBencodeString(key: String, in text: String) -> String? {
        guard let keyRange = text.range(of: key) else { return nil }
        let afterKey = text[keyRange.upperBound...]
        guard let colonIdx = afterKey.firstIndex(of: ":") else { return nil }
        guard let length = Int(afterKey[..<colonIdx]), length > 0 else { return nil }
        let valueStart = afterKey.index(after: colonIdx)
        guard let valueEnd = afterKey.index(valueStart, offsetBy: length, limitedBy: afterKey.endIndex) else { return nil }
        return String(afterKey[valueStart..<valueEnd])
    }
}
