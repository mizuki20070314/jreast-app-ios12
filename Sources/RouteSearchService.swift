import Foundation

final class RouteSearchService {
    static let shared = RouteSearchService()
    private let session: URLSession

    private init() {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 15
        cfg.timeoutIntervalForResource = 20
        session = URLSession(configuration: cfg)
    }

    func searchRoutes(query: RouteSearchQuery, date: Date, completion: @escaping (Result<[RouteResult], Error>) -> Void) {
        let from = query.from.trimmingCharacters(in: .whitespacesAndNewlines)
        let to = query.to.trimmingCharacters(in: .whitespacesAndNewlines)
        let via = query.via.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !from.isEmpty, !to.isEmpty else {
            DispatchQueue.main.async {
                completion(.failure(NSError(domain: "RouteSearch", code: -1, userInfo: [NSLocalizedDescriptionKey: "出発駅と到着駅を入力してください"])))
            }
            return
        }

        let cal = Calendar(identifier: .gregorian)
        let comps = cal.dateComponents(in: TimeZone(identifier: "Asia/Tokyo") ?? .current, from: date)
        let year = comps.year ?? 2026
        let month = String(format: "%02d", comps.month ?? 1)
        let day = String(format: "%02d", comps.day ?? 1)
        let hour = String(format: "%02d", comps.hour ?? 12)
        let minVal = comps.minute ?? 0
        let m1 = minVal / 10
        let m2 = minVal % 10

        var urlComps = URLComponents(string: "https://transit.yahoo.co.jp/search/result")!
        var items: [URLQueryItem] = [
            URLQueryItem(name: "from", value: from),
            URLQueryItem(name: "to", value: to),
            URLQueryItem(name: "y", value: "\(year)"),
            URLQueryItem(name: "m", value: month),
            URLQueryItem(name: "d", value: day),
            URLQueryItem(name: "hh", value: hour),
            URLQueryItem(name: "m1", value: "\(m1)"),
            URLQueryItem(name: "m2", value: "\(m2)"),
            URLQueryItem(name: "type", value: "\(query.timeType.rawValue)"),
            URLQueryItem(name: "s", value: "\(query.sortOrder.rawValue)"),
            URLQueryItem(name: "ticket", value: query.useIC ? "ic" : "normal"),
            URLQueryItem(name: "expkind", value: "1"),
            URLQueryItem(name: "ws", value: "3")
        ]
        if !via.isEmpty {
            items.append(URLQueryItem(name: "via", value: via))
        }
        urlComps.queryItems = items

        guard let url = urlComps.url else {
            DispatchQueue.main.async {
                completion(.failure(NSError(domain: "RouteSearch", code: -1, userInfo: [NSLocalizedDescriptionKey: "検索URLの作成に失敗しました"])))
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
                    completion(.failure(NSError(domain: "RouteSearch", code: -2, userInfo: [NSLocalizedDescriptionKey: "経路データの取得に失敗しました"])))
                }
                return
            }

            guard let jsonText = HTMLHelper.firstMatch(pattern: #"<script id="__NEXT_DATA__"[^>]*>(.*?)</script>"#, in: html),
                  let jsonData = jsonText.data(using: .utf8),
                  let root = try? JSONSerialization.jsonObject(with: jsonData, options: []) as? [String: Any],
                  let props = root["props"] as? [String: Any],
                  let pageProps = props["pageProps"] as? [String: Any],
                  let navi = pageProps["naviSearchParam"] as? [String: Any],
                  let features = navi["featureInfoList"] as? [[String: Any]] else {
                DispatchQueue.main.async {
                    completion(.failure(NSError(domain: "RouteSearch", code: -3, userInfo: [NSLocalizedDescriptionKey: "該当する経路が見つかりませんでした。駅名を確認してください。"])))
                }
                return
            }

            var results: [RouteResult] = []
            for (idx, feature) in features.enumerated() {
                guard let summary = feature["summaryInfo"] as? [String: Any] else { continue }
                let depTime = summary["departureTime"] as? String ?? ""
                let arrTime = summary["arrivalTime"] as? String ?? ""
                let totalTime = summary["totalTime"] as? String ?? ""
                let totalPrice = summary["totalPrice"] as? String ?? ""
                let transferStr = summary["transferCount"] as? String ?? "0"
                let transferCount = Int(transferStr) ?? 0
                let distance = summary["distance"] as? String ?? ""
                let isFast = summary["isFast"] as? Bool ?? false
                let isCheap = summary["isCheap"] as? Bool ?? false
                let isEasy = summary["isEasy"] as? Bool ?? false

                var passes: [(months: String, price: String)] = []
                if let teikiList = summary["teiki"] as? [[String: Any]] {
                    for t in teikiList {
                        let m = t["month"] as? String ?? ""
                        let p = t["price"] as? String ?? ""
                        if !m.isEmpty && !p.isEmpty {
                            passes.append((months: "\(m)ヶ月", price: "\(p)円"))
                        }
                    }
                }

                var legs: [RouteLeg] = []
                if let edges = feature["edgeInfoList"] as? [[String: Any]], edges.count >= 2 {
                    var seenFareGroups = Set<String>()
                    for i in 0..<(edges.count - 1) {
                        let cur = edges[i]
                        let nxt = edges[i + 1]
                        let fromSt = cur["stationName"] as? String ?? ""
                        let toSt = nxt["stationName"] as? String ?? ""
                        let railFull = cur["railName"] as? String ?? ""
                        let railBase = cur["railNameExcludingDestination"] as? String ?? railFull
                        let dest = cur["destination"] as? String ?? ""

                        let curTimes = cur["timeInfo"] as? [[String: Any]] ?? []
                        let nxtTimes = nxt["timeInfo"] as? [[String: Any]] ?? []
                        let legDep = (curTimes.last?["time"] as? String) ?? ""
                        let legArr = (nxtTimes.first?["time"] as? String) ?? ""

                        var depPlat = ""
                        var arrPlat = ""
                        var walkNote = ""
                        if let riding = cur["ridingPositionInfo"] as? [String: Any] {
                            if let dArr = riding["departure"] as? [String], !dArr.isEmpty {
                                depPlat = dArr.joined()
                            }
                            if let aArr = riding["arrival"] as? [String], !aArr.isEmpty {
                                arrPlat = aArr.joined()
                            }
                            if let posArr = riding["position"] as? [String], !posArr.isEmpty {
                                walkNote = posArr.joined(separator: " ")
                            }
                        }

                        var fareText = ""
                        var expFareText = ""
                        if let priceInfo = cur["priceInfo"] as? [String: Any] {
                            if let p = priceInfo["price"] as? String, !p.isEmpty, p != "0" {
                                let groupKey = priceInfo["edgeGroup"] as? String ?? ""
                                if !groupKey.isEmpty {
                                    if !seenFareGroups.contains(groupKey) {
                                        seenFareGroups.insert(groupKey)
                                        let parts = groupKey.components(separatedBy: "_")
                                        if parts.count == 2, let gStart = Int(parts[0]), let gEnd = Int(parts[1]), gStart < gEnd {
                                            let endIdx = min(gEnd + 1, edges.count - 1)
                                            let rawStart = edges[gStart]["stationName"] as? String ?? fromSt
                                            let rawEnd = edges[endIdx]["stationName"] as? String ?? toSt
                                            let cleanStart = rawStart.components(separatedBy: "(").first ?? rawStart
                                            let cleanEnd = rawEnd.components(separatedBy: "(").first ?? rawEnd
                                            fareText = "通し運賃 \(p)円（\(cleanStart)〜\(cleanEnd)）"
                                        } else {
                                            fareText = "運賃 \(p)円"
                                        }
                                    }
                                } else {
                                    fareText = "運賃 \(p)円"
                                }
                            }
                            if let ep = priceInfo["expPrice"] as? String, !ep.isEmpty, ep != "0" {
                                let expType = priceInfo["expType"] as? String ?? "特急料金"
                                expFareText = "\(expType) \(ep)円"
                            }
                        }

                        var stops: [RouteStop] = []
                        if let stopList = cur["stopStationList"] as? [[String: Any]] {
                            for st in stopList {
                                let sName = st["name"] as? String ?? ""
                                let sTime = st["departureTime"] as? String ?? ""
                                if !sName.isEmpty {
                                    stops.append(RouteStop(name: sName, departureTime: sTime))
                                }
                            }
                        }

                        var lineColorHex: String? = nil
                        if let accessInfo = cur["accessInfo"] as? [String: Any],
                           let hex = accessInfo["color"] as? String, !hex.isEmpty {
                            lineColorHex = hex
                        }

                        let isWalk = railFull.contains("徒歩")
                        let isFirstStation = cur["firstStation"] as? Bool ?? false
                        legs.append(RouteLeg(
                            fromStation: fromSt,
                            toStation: toSt,
                            departureTime: legDep,
                            arrivalTime: legArr,
                            lineName: railBase.isEmpty ? railFull : railBase,
                            destination: dest,
                            departurePlatform: depPlat,
                            arrivalPlatform: arrPlat,
                            fareText: fareText,
                            expFareText: expFareText,
                            isWalk: isWalk,
                            isFirstStation: isFirstStation,
                            walkNote: walkNote,
                            lineColorHex: lineColorHex,
                            stops: stops
                        ))
                    }
                }

                results.append(RouteResult(
                    index: idx + 1,
                    departureTime: depTime,
                    arrivalTime: arrTime,
                    totalTime: totalTime,
                    totalPrice: totalPrice.isEmpty ? "-" : "\(totalPrice)円",
                    transferCount: transferCount,
                    distance: distance,
                    isFast: isFast,
                    isCheap: isCheap,
                    isEasy: isEasy,
                    commuterPasses: passes,
                    legs: legs
                ))
            }

            DispatchQueue.main.async {
                if results.isEmpty {
                    completion(.failure(NSError(domain: "RouteSearch", code: -4, userInfo: [NSLocalizedDescriptionKey: "経路が見つかりませんでした。駅名を確認してください。"])))
                } else {
                    completion(.success(results))
                }
            }
        }.resume()
    }
}
