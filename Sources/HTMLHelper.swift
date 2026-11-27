import Foundation

enum HTMLHelper {
    static let mobileUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 12_5_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/12.1.2 Mobile/15E148 Safari/604.1"

    static func makeRequest(url: URL) -> URLRequest {
        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        req.setValue(mobileUserAgent, forHTTPHeaderField: "User-Agent")
        req.setValue("text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8", forHTTPHeaderField: "Accept")
        req.setValue("ja-JP,ja;q=0.9", forHTTPHeaderField: "Accept-Language")
        return req
    }

    static func stripTags(_ html: String) -> String {
        var s = html.replacingOccurrences(of: "<br\\s*/?>", with: "\n", options: .regularExpression)
        s = s.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        s = decodeEntities(s)
        let lines = s.components(separatedBy: .newlines).map {
            $0.replacingOccurrences(of: "[ \\t\\r]+", with: " ", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }.filter { !$0.isEmpty }
        return lines.joined(separator: "\n")
    }

    static func decodeEntities(_ text: String) -> String {
        var result = text
        let map: [(String, String)] = [
            ("&amp;", "&"),
            ("&lt;", "<"),
            ("&gt;", ">"),
            ("&quot;", "\""),
            ("&#39;", "'"),
            ("&apos;", "'"),
            ("&nbsp;", " "),
            ("&#x2F;", "/"),
            ("&yen;", "¥")
        ]
        for (k, v) in map {
            result = result.replacingOccurrences(of: k, with: v)
        }
        return result
    }

    static func matches(pattern: String, in text: String, options: NSRegularExpression.Options = [.dotMatchesLineSeparators]) -> [[String]] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else {
            return []
        }
        let nsText = text as NSString
        let results = regex.matches(in: text, options: [], range: NSRange(location: 0, length: nsText.length))
        return results.map { match in
            var groups: [String] = []
            for i in 0..<match.numberOfRanges {
                let r = match.range(at: i)
                if r.location != NSNotFound {
                    groups.append(nsText.substring(with: r))
                } else {
                    groups.append("")
                }
            }
            return groups
        }
    }

    static func firstMatch(pattern: String, in text: String, group: Int = 1) -> String? {
        let all = matches(pattern: pattern, in: text)
        guard let first = all.first, group < first.count else { return nil }
        return first[group]
    }
}
