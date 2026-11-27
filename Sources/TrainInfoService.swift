import Foundation

final class TrainInfoService {
    static let shared = TrainInfoService()
    private let session: URLSession

    private init() {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 15
        cfg.timeoutIntervalForResource = 20
        session = URLSession(configuration: cfg)
    }

    func fetchAreaSummaries(completion: @escaping ([AreaSummary]) -> Void) {
        guard let url = URL(string: "https://traininfo.jreast.co.jp/train_info/infotop.aspx") else {
            DispatchQueue.main.async { completion([]) }
            return
        }
        session.dataTask(with: HTMLHelper.makeRequest(url: url)) { data, _, _ in
            guard let data = data, let text = String(data: data, encoding: .utf8) else {
                DispatchQueue.main.async { completion([]) }
                return
            }
            let pattern = #"<li class="([^"]+)">\s*<a href="/train_info/([a-z]+)\.aspx"[^>]*>.*?alt="([^"]*)"#
            let rows = HTMLHelper.matches(pattern: pattern, in: text)
            var summaries: [AreaSummary] = []
            for row in rows {
                guard row.count >= 4, let area = TrainArea(rawValue: row[2]) else { continue }
                let kind = self.parseStatusKind(cssClass: row[1], text: row[3])
                summaries.append(AreaSummary(area: area, status: kind, statusText: row[3]))
            }
            DispatchQueue.main.async { completion(summaries) }
        }.resume()
    }

    func fetchAreaStatus(area: TrainArea, completion: @escaping (Result<(updatedAt: String, items: [LineStatusItem]), Error>) -> Void) {
        guard let url = URL(string: area.pageURL) else {
            DispatchQueue.main.async {
                completion(.failure(NSError(domain: "TrainInfo", code: -1, userInfo: [NSLocalizedDescriptionKey: "URLが不正です"])))
            }
            return
        }
        session.dataTask(with: HTMLHelper.makeRequest(url: url)) { data, _, error in
            if let error = error {
                DispatchQueue.main.async { completion(.failure(error)) }
                return
            }
            guard let data = data, let html = String(data: data, encoding: .utf8) else {
                DispatchQueue.main.async {
                    completion(.failure(NSError(domain: "TrainInfo", code: -2, userInfo: [NSLocalizedDescriptionKey: "データの読み込みに失敗しました"])))
                }
                return
            }

            let updatedAt = HTMLHelper.firstMatch(pattern: #"(\d{4}年\d{1,2}月\d{1,2}日\s*\d{1,2}時\d{1,2}分\s*現在)"#, in: html) ?? ""
            var items: [LineStatusItem] = []

            // Parse by direction sections
            let sectionPattern = #"<section class="traininfo-routes__direction"[^>]*>(.*?)</section>"#
            let sections = HTMLHelper.matches(pattern: sectionPattern, in: html)

            if !sections.isEmpty {
                for sec in sections {
                    let body = sec[1]
                    let secTitle = HTMLHelper.stripTags(HTMLHelper.firstMatch(pattern: #"<h2[^>]*>(.*?)</h2>"#, in: body) ?? area.fullTitle)
                    items.append(contentsOf: self.parseRouteItems(in: body, area: area, sectionName: secTitle))
                }
            } else {
                items.append(contentsOf: self.parseRouteItems(in: html, area: area, sectionName: area.fullTitle))
            }

            // Merge duplicate line IDs (e.g. a line appearing with both adjust and info)
            var merged: [LineStatusItem] = []
            var seenIndex: [String: Int] = [:]
            for item in items {
                let key = "\(item.area.rawValue):\(item.lineName):\(item.sectionName)"
                if let idx = seenIndex[key] {
                    let existing = merged[idx]
                    // Prioritize adjust > delay > info > normal
                    if self.statusPriority(item.statusKind) > self.statusPriority(existing.statusKind) {
                        merged[idx] = item
                    }
                } else {
                    seenIndex[key] = merged.count
                    merged.append(item)
                }
            }

            DispatchQueue.main.async {
                completion(.success((updatedAt: updatedAt, items: merged)))
            }
        }.resume()
    }

    private func parseRouteItems(in html: String, area: TrainArea, sectionName: String) -> [LineStatusItem] {
        let itemPattern = #"<li class="traininfo-routes__table__item">(.*?)</li>"#
        let blocks = HTMLHelper.matches(pattern: itemPattern, in: html)
        var result: [LineStatusItem] = []

        for block in blocks {
            let content = block[1]
            let rawName = HTMLHelper.firstMatch(pattern: #"class="traininfo-routes__name"[^>]*>(.*?)</span>"#, in: content) ?? ""
            let lineName = HTMLHelper.stripTags(rawName)
            guard !lineName.isEmpty else { continue }

            let code = HTMLHelper.firstMatch(pattern: #"class="traininfo-routes__icon"[^>]*>.*?alt="([^"]*)""#, in: content) ?? ""
            let href = HTMLHelper.decodeEntities(HTMLHelper.firstMatch(pattern: #"href="([^"]*line\.aspx[^"]*)""#, in: content) ?? "")
            let fullURL = href.hasPrefix("http") ? href : (href.isEmpty ? area.pageURL : "https://traininfo.jreast.co.jp\(href)")

            let statusMatches = HTMLHelper.matches(pattern: #"class="traininfo-routes__status\s+([^"]+)"[^>]*>(.*?)</p>"#, in: content)
            var statusClass = "normal"
            var statusText = "平常運転"
            if let first = statusMatches.first, first.count >= 3 {
                statusClass = first[1]
                statusText = HTMLHelper.stripTags(first[2])
            }
            let kind = parseStatusKind(cssClass: statusClass, text: statusText)
            let lineId = HTMLHelper.firstMatch(pattern: #"lineid=([^&]+)"#, in: fullURL) ?? "\(area.rawValue)_\(lineName)"

            result.append(LineStatusItem(
                id: "\(area.rawValue)_\(lineId)",
                area: area,
                sectionName: sectionName,
                lineCode: code,
                lineName: lineName,
                statusKind: kind,
                statusText: statusText.isEmpty ? kind.label : statusText,
                detailURL: fullURL
            ))
        }
        return result
    }

    func fetchLineDetail(url urlString: String, lineName: String, completion: @escaping (Result<LineDetail, Error>) -> Void) {
        guard let url = URL(string: urlString) else {
            DispatchQueue.main.async {
                completion(.failure(NSError(domain: "TrainInfo", code: -1, userInfo: [NSLocalizedDescriptionKey: "URLが不正です"])))
            }
            return
        }
        session.dataTask(with: HTMLHelper.makeRequest(url: url)) { data, _, error in
            if let error = error {
                DispatchQueue.main.async { completion(.failure(error)) }
                return
            }
            guard let data = data, let html = String(data: data, encoding: .utf8) else {
                DispatchQueue.main.async {
                    completion(.failure(NSError(domain: "TrainInfo", code: -2, userInfo: [NSLocalizedDescriptionKey: "詳細情報の取得に失敗しました"])))
                }
                return
            }

            let updatedAt = HTMLHelper.firstMatch(pattern: #"(\d{4}年\d{1,2}月\d{1,2}日\s*\d{1,2}時\d{1,2}分\s*現在)"#, in: html) ?? ""
            var statuses: [(kind: OperationStatusKind, label: String, body: String)] = []

            let itemPattern = #"<li class="traininfo-line-info__item">(.*?)</li>"#
            for match in HTMLHelper.matches(pattern: itemPattern, in: html) {
                let block = match[1]
                let stMatches = HTMLHelper.matches(pattern: #"class="traininfo-line-info__status\s+([^"]+)"[^>]*>\s*<span[^>]*>(.*?)</span>"#, in: block)
                let css = stMatches.first?[1] ?? "normal"
                let label = HTMLHelper.stripTags(stMatches.first?[2] ?? "平常運転")
                let noteHTML = HTMLHelper.firstMatch(pattern: #"class="traininfo-line-info__note"[^>]*>(.*?)</div>"#, in: block) ?? ""
                let body = HTMLHelper.stripTags(noteHTML)
                let kind = self.parseStatusKind(cssClass: css, text: label)
                statuses.append((kind: kind, label: label.isEmpty ? kind.label : label, body: body.isEmpty ? "現在、平常どおり運転しています。" : body))
            }

            if statuses.isEmpty {
                statuses.append((kind: .normal, label: "平常運転", body: "現在、平常どおり運転しています。"))
            }

            // Transfer info (振替輸送情報)
            var transferInfo = "現在、振替輸送情報はございません。"
            if let trBlock = HTMLHelper.firstMatch(pattern: #"振替輸送情報</h2>\s*</div>(.*?)</section>"#, in: html) {
                let cleaned = HTMLHelper.stripTags(trBlock)
                if !cleaned.isEmpty { transferInfo = cleaned }
            }

            let detail = LineDetail(
                lineName: lineName,
                updatedAt: updatedAt,
                statuses: statuses,
                transferInfo: transferInfo,
                webURL: urlString
            )
            DispatchQueue.main.async { completion(.success(detail)) }
        }.resume()
    }

    func fetchDelayCertificates(completion: @escaping (Result<[DelayCertificateRow], Error>) -> Void) {
        guard let url = URL(string: "https://traininfo.jreast.co.jp/delay_certificate/") else {
            DispatchQueue.main.async { completion(.success([])) }
            return
        }
        session.dataTask(with: HTMLHelper.makeRequest(url: url)) { data, _, error in
            if let error = error {
                DispatchQueue.main.async { completion(.failure(error)) }
                return
            }
            guard let data = data, let html = String(data: data, encoding: .utf8) else {
                DispatchQueue.main.async { completion(.success([])) }
                return
            }

            let timeWindows = ["始発～7時", "7時～10時", "10時～16時", "16時～21時", "21時～終電"]
            var rows: [DelayCertificateRow] = []
            let trMatches = HTMLHelper.matches(pattern: #"<tbody>(.*?)</tbody>"#, in: html)
            guard let tbody = trMatches.first?[1] else {
                DispatchQueue.main.async { completion(.success([])) }
                return
            }

            for tr in HTMLHelper.matches(pattern: #"<tr[^>]*>(.*?)</tr>"#, in: tbody) {
                let rowHTML = tr[1]
                let lineName = HTMLHelper.stripTags(HTMLHelper.firstMatch(pattern: #"class="delaycertificate-table__routename"[^>]*>(.*?)</span>"#, in: rowHTML) ?? "")
                guard !lineName.isEmpty else { continue }
                let code = HTMLHelper.firstMatch(pattern: #"class="delaycertificate-table__icon[^"]*"[^>]*>.*?alt="([^"]*)""#, in: rowHTML) ?? ""
                let tds = HTMLHelper.matches(pattern: #"<td[^>]*>(.*?)</td>"#, in: rowHTML)
                var slots: [DelayCertificateSlot] = []
                for (i, td) in tds.enumerated() {
                    let cell = td[1]
                    if let hrefRaw = HTMLHelper.firstMatch(pattern: #"href="([^"]*pop\.aspx[^"]*)""#, in: cell) {
                        let href = HTMLHelper.decodeEntities(hrefRaw)
                        let full = href.hasPrefix("http") ? href : "https://traininfo.jreast.co.jp\(href)"
                        let minText = HTMLHelper.stripTags(cell)
                        let win = i < timeWindows.count ? timeWindows[i] : "時間帯\(i + 1)"
                        slots.append(DelayCertificateSlot(timeWindow: win, minutesText: minText, certURL: full))
                    }
                }
                rows.append(DelayCertificateRow(lineCode: code, lineName: lineName, slots: slots))
            }

            DispatchQueue.main.async { completion(.success(rows)) }
        }.resume()
    }

    private func parseStatusKind(cssClass: String, text: String) -> OperationStatusKind {
        let lower = cssClass.lowercased()
        if lower.contains("adjust") || lower.contains("suspend") || text.contains("見合わせ") || text.contains("運休") {
            return .adjust
        }
        if lower.contains("delay") || text.contains("遅延") || text.contains("遅れ") {
            return .delay
        }
        if lower.contains("info") || text.contains("お知らせ") {
            return .info
        }
        if lower.contains("normal") || text.contains("平常") {
            return .normal
        }
        return .unknown
    }

    private func statusPriority(_ kind: OperationStatusKind) -> Int {
        switch kind {
        case .adjust: return 4
        case .delay: return 3
        case .info: return 2
        case .normal: return 1
        case .unknown: return 0
        }
    }
}
