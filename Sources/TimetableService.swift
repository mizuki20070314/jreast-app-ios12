import Foundation

final class TimetableService {
    static let shared = TimetableService()
    private let session: URLSession

    private init() {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 15
        cfg.timeoutIntervalForResource = 20
        session = URLSession(configuration: cfg)
    }

    func searchStations(query: String, completion: @escaping (Result<[StationInfo], Error>) -> Void) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://timetables.jreast.co.jp/cgi-bin/st_search.cgi?mode=0&ekimei=\(encoded)") else {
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

            var results: [StationInfo] = []
            // Extract inside <table class="result_01">
            let tableHTML = HTMLHelper.firstMatch(pattern: #"<table class="result_01"[^>]*>(.*?)</table>"#, in: html) ?? ""
            let rows = HTMLHelper.matches(pattern: #"<tr>(.*?)</tr>"#, in: tableHTML)
            for row in rows {
                let r = row[1]
                let linkMatches = HTMLHelper.matches(pattern: #"<th class="eki"[^>]*>\s*<a href="[^"]*list(\d+)\.html"[^>]*>(.*?)</a>"#, in: r)
                guard let first = linkMatches.first, first.count >= 3 else { continue }
                let code = first[1]
                let rawTitle = HTMLHelper.stripTags(first[2])
                var name = rawTitle
                var reading = ""
                if let openIdx = rawTitle.firstIndex(of: "("), let closeIdx = rawTitle.lastIndex(of: ")"), openIdx < closeIdx {
                    name = String(rawTitle[..<openIdx])
                    reading = String(rawTitle[rawTitle.index(after: openIdx)..<closeIdx])
                }
                let pref = HTMLHelper.stripTags(HTMLHelper.firstMatch(pattern: #"<td class="token"[^>]*>(.*?)</td>"#, in: r) ?? "")
                let rosenHTML = HTMLHelper.firstMatch(pattern: #"<td class="rosen"[^>]*>(.*?)</td>"#, in: r) ?? ""
                let lineSpans = HTMLHelper.matches(pattern: #"<span>(.*?)</span>"#, in: rosenHTML).map { HTMLHelper.stripTags($0[1]) }

                results.append(StationInfo(code: code, name: name, reading: reading, prefecture: pref, lines: lineSpans))
            }

            DispatchQueue.main.async { completion(.success(results)) }
        }.resume()
    }

    func fetchStationDirections(station: StationInfo, completion: @escaping (Result<[StationLineDirection], Error>) -> Void) {
        guard let url = URL(string: station.timetableListURL) else {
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

            var directions: [StationLineDirection] = []
            let sections = HTMLHelper.matches(pattern: #"<section class="l-section l-default[^"]*">(.*?)</section>"#, in: html)
            for sec in sections {
                let body = sec[1]
                guard body.contains("result_02") else { continue }
                let category = HTMLHelper.stripTags(HTMLHelper.firstMatch(pattern: #"<h2[^>]*>(.*?)</h2>"#, in: body) ?? "路線")
                let rows = HTMLHelper.matches(pattern: #"<tr>\s*<th>(.*?)</th>\s*<td>(.*?)</td>(.*?)</tr>"#, in: body)
                for row in rows {
                    guard row.count >= 4 else { continue }
                    let lineName = HTMLHelper.stripTags(row[1])
                    let dirName = HTMLHelper.stripTags(row[2])
                    let cells = row[3]

                    let weekdayRel = HTMLHelper.firstMatch(pattern: #"<td class="weekday"[^>]*>\s*<a href="([^"]*/timetable/tt[^"]+\.html)""#, in: cells)
                    let holidayRel = HTMLHelper.firstMatch(pattern: #"<td class="holiday"[^>]*>\s*<a href="([^"]*/timetable/tt[^"]+\.html)""#, in: cells)

                    let wURL = weekdayRel.flatMap { URL(string: $0, relativeTo: url)?.absoluteString }
                    let hURL = holidayRel.flatMap { URL(string: $0, relativeTo: url)?.absoluteString }

                    if wURL != nil || hURL != nil {
                        directions.append(StationLineDirection(
                            category: category,
                            lineName: lineName,
                            direction: dirName,
                            weekdayURL: wURL,
                            holidayURL: hURL
                        ))
                    }
                }
            }
            DispatchQueue.main.async { completion(.success(directions)) }
        }.resume()
    }

    func fetchTimetable(url urlString: String, stationName: String, lineDirection: String, isHoliday: Bool, completion: @escaping (Result<TimetableData, Error>) -> Void) {
        guard let url = URL(string: urlString) else {
            DispatchQueue.main.async {
                completion(.failure(NSError(domain: "Timetable", code: -1, userInfo: [NSLocalizedDescriptionKey: "時刻表URLが不正です"])))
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
                    completion(.failure(NSError(domain: "Timetable", code: -2, userInfo: [NSLocalizedDescriptionKey: "時刻表を取得できませんでした"])))
                }
                return
            }

            var byHour: [(hour: Int, entries: [TimetableEntry])] = []
            let rowMatches = HTMLHelper.matches(pattern: #"<tr id="time_(\d+)"[^>]*>(.*?)</tr>"#, in: html)
            for row in rowMatches {
                guard row.count >= 3, let hour = Int(row[1]) else { continue }
                let rowBody = row[2]
                let itemPattern = #"<div class="timetable_time"[^>]*data-train="([^"]*)"[^>]*data-dest="([^"]*)"[^>]*data-misc="([^"]*)"[^>]*>(.*?)</div>"#
                let items = HTMLHelper.matches(pattern: itemPattern, in: rowBody)
                var entries: [TimetableEntry] = []
                for it in items {
                    guard it.count >= 5 else { continue }
                    let trainMark = HTMLHelper.decodeEntities(it[1])
                    let destMark = HTMLHelper.decodeEntities(it[2])
                    let miscMark = HTMLHelper.decodeEntities(it[3])
                    let inner = it[4]

                    let minStr = HTMLHelper.stripTags(HTMLHelper.firstMatch(pattern: #"<span class="minute"[^>]*>(.*?)</span>"#, in: inner) ?? "")
                    guard let minute = Int(minStr.trimmingCharacters(in: .whitespacesAndNewlines)) else { continue }
                    let colorClass = HTMLHelper.firstMatch(pattern: #"class="(txt_[a-z]+)""#, in: inner) ?? "txt_black"
                    let hrefRel = HTMLHelper.firstMatch(pattern: #"href="([^"]+/train/[^"]+\.html)""#, in: inner)
                    let detailURL = hrefRel.flatMap { URL(string: $0, relativeTo: url)?.absoluteString }

                    entries.append(TimetableEntry(
                        hour: hour,
                        minute: minute,
                        trainMark: trainMark,
                        destMark: destMark,
                        miscMark: miscMark,
                        colorClass: colorClass,
                        trainDetailURL: detailURL
                    ))
                }
                if !entries.isEmpty {
                    byHour.append((hour: hour, entries: entries))
                }
            }

            // Parse legend
            var trainLegend: [String: String] = [:]
            var destLegend: [String: String] = [:]
            var miscLegend: [String] = []

            if let legendHTML = HTMLHelper.firstMatch(pattern: #"<div class="timetable-daydetail-legend"[^>]*>(.*?)</div>"#, in: html) {
                let dls = HTMLHelper.matches(pattern: #"<dl>(.*?)</dl>"#, in: legendHTML)
                for dl in dls {
                    let dt = HTMLHelper.stripTags(HTMLHelper.firstMatch(pattern: #"<dt>(.*?)</dt>"#, in: dl[1]) ?? "")
                    let spans = HTMLHelper.matches(pattern: #"<span[^>]*>(.*?)</span>"#, in: dl[1]).map { HTMLHelper.stripTags($0[1]) }
                    for sp in spans {
                        if dt.contains("列車種別") || dt.contains("列車名") {
                            let parts = sp.components(separatedBy: "=")
                            if parts.count == 2 { trainLegend[parts[0]] = parts[1] }
                        } else if dt.contains("行き先") || dt.contains("経由") {
                            let parts = sp.components(separatedBy: "=")
                            if parts.count == 2 { destLegend[parts[0]] = parts[1] }
                        } else if !sp.isEmpty {
                            miscLegend.append(sp)
                        }
                    }
                }
            }

            let dataObj = TimetableData(
                title: "\(stationName)駅 時刻表",
                stationName: stationName,
                lineDirection: lineDirection,
                isHoliday: isHoliday,
                entriesByHour: byHour,
                trainLegend: trainLegend,
                destLegend: destLegend,
                miscLegend: miscLegend
            )
            DispatchQueue.main.async { completion(.success(dataObj)) }
        }.resume()
    }

    func fetchTrainDetail(url urlString: String, completion: @escaping (Result<TrainStopDetail, Error>) -> Void) {
        guard let url = URL(string: urlString) else {
            DispatchQueue.main.async {
                completion(.failure(NSError(domain: "Timetable", code: -1, userInfo: [NSLocalizedDescriptionKey: "URLが不正です"])))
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
                    completion(.failure(NSError(domain: "Timetable", code: -2, userInfo: [NSLocalizedDescriptionKey: "列車情報を取得できませんでした"])))
                }
                return
            }

            let table = HTMLHelper.firstMatch(pattern: #"<table id="tbl_train"[^>]*>(.*?)</table>"#, in: html) ?? html
            var trainType = ""
            var trainName = ""
            var trainNumber = ""
            var facilities: [String] = []
            var stops: [TrainStopItem] = []

            for tr in HTMLHelper.matches(pattern: #"<tr class="train"[^>]*>\s*<th>(.*?)</th>\s*<td[^>]*>(.*?)</td>\s*</tr>"#, in: table) {
                let k = HTMLHelper.stripTags(tr[1])
                let v = HTMLHelper.stripTags(tr[2])
                if k.contains("列車種別") { trainType = v }
                else if k.contains("列車名") { trainName = v }
                else if k.contains("列車番号") { trainNumber = v }
                else if k.contains("設備") {
                    facilities = HTMLHelper.matches(pattern: #"<li>(.*?)</li>"#, in: tr[2]).map { HTMLHelper.stripTags($0[1]) }.filter { !$0.isEmpty }
                }
            }

            for tr in HTMLHelper.matches(pattern: #"<tr class="time"[^>]*>(.*?)</tr>"#, in: table) {
                let row = tr[1]
                let thHTML = HTMLHelper.firstMatch(pattern: #"<th class="time"[^>]*>(.*?)</th>"#, in: row) ?? ""
                let stationName = HTMLHelper.stripTags(thHTML)
                guard !stationName.isEmpty else { continue }
                let stationCode = HTMLHelper.firstMatch(pattern: #"list(\d+)\.html"#, in: thHTML)

                let timeCell = HTMLHelper.firstMatch(pattern: #"<td class="time"[^>]*>(.*?)</td>"#, in: row) ?? ""
                let lis = HTMLHelper.matches(pattern: #"<li>(.*?)</li>"#, in: timeCell).map { HTMLHelper.stripTags($0[1]) }
                var arr = ""
                var dep = ""
                for li in lis {
                    if li.contains("着") { arr = li }
                    else if li.contains("発") { dep = li }
                    else if !li.isEmpty && dep.isEmpty { dep = li }
                }

                let platCell = HTMLHelper.firstMatch(pattern: #"<td class="platform"[^>]*>(.*?)</td>"#, in: row) ?? ""
                let platform = HTMLHelper.stripTags(platCell)

                stops.append(TrainStopItem(
                    stationName: stationName,
                    arrivalTime: arr,
                    departureTime: dep,
                    platform: platform,
                    stationCode: stationCode
                ))
            }

            let title = trainName.isEmpty ? "\(trainType) \(trainNumber)" : "\(trainType) \(trainName)"
            let detail = TrainStopDetail(
                title: title.trimmingCharacters(in: .whitespaces),
                trainType: trainType,
                trainName: trainName,
                trainNumber: trainNumber,
                facilities: facilities,
                stops: stops
            )
            DispatchQueue.main.async { completion(.success(detail)) }
        }.resume()
    }
}
