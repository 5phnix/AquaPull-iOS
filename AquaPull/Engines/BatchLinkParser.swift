import Foundation

/// Expands bulk URL lists and bracketed numeric ranges like `https://example.com/part[01-05].zip`.
enum BatchLinkParser {
    static func expand(_ input: String) -> [String] {
        let lines = input
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var results: [String] = []
        let pattern = #"\[(\d+)-(\d+)\]"#
        let regex = try? NSRegularExpression(pattern: pattern)

        for line in lines {
            guard let regex,
                  let match = regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)),
                  let startRange = Range(match.range(at: 1), in: line),
                  let endRange = Range(match.range(at: 2), in: line),
                  let fullRange = Range(match.range(at: 0), in: line),
                  let start = Int(line[startRange]),
                  let end = Int(line[endRange]),
                  start <= end,
                  (end - start) <= 200 else {
                results.append(line)
                continue
            }

            let padWidth = line[startRange].count
            for num in start...end {
                let formatted = String(format: "%0\(padWidth)d", num)
                results.append(line.replacingCharacters(in: fullRange, with: formatted))
            }
        }
        return results
    }
}
