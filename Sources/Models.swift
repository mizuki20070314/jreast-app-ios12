import UIKit

enum TrainArea: String, CaseIterable {
    case kanto
    case tohoku
    case shinetsu
    case chyokyori
    case shinkansen

    var title: String {
        switch self {
        case .kanto: return "関東"
        case .tohoku: return "東北"
        case .shinetsu: return "信越"
        case .chyokyori: return "特急等"
        case .shinkansen: return "新幹線"
        }
    }

    var fullTitle: String {
        switch self {
        case .kanto: return "関東エリア"
        case .tohoku: return "東北エリア"
        case .shinetsu: return "信越エリア"
        case .chyokyori: return "在来線特急等"
        case .shinkansen: return "新幹線"
        }
    }

    var pageURL: String {
        return "https://traininfo.jreast.co.jp/train_info/\(rawValue).aspx"
    }
}

enum OperationStatusKind: String {
    case normal
    case delay
    case adjust
    case info
    case unknown

    var label: String {
        switch self {
        case .normal: return "平常運転"
        case .delay: return "遅延"
        case .adjust: return "運転見合わせ"
        case .info: return "お知らせ"
        case .unknown: return "確認中"
        }
    }

    var color: UIColor {
        switch self {
        case .normal: return Theme.statusNormal
        case .delay: return Theme.statusDelay
        case .adjust: return Theme.statusSuspend
        case .info: return Theme.statusInfo
        case .unknown: return UIColor.gray
        }
    }

    var isAbnormal: Bool {
        return self != .normal && self != .unknown
    }
}

struct AreaSummary {
    let area: TrainArea
    let status: OperationStatusKind
    let statusText: String
}

struct LineStatusItem {
    let id: String
    let area: TrainArea
    let sectionName: String
    let lineCode: String
    let lineName: String
    let statusKind: OperationStatusKind
    let statusText: String
    let detailURL: String
}

struct LineDetail {
    let lineName: String
    let updatedAt: String
    let statuses: [(kind: OperationStatusKind, label: String, body: String)]
    let transferInfo: String
    let webURL: String
}

struct DelayCertificateSlot {
    let timeWindow: String
    let minutesText: String
    let certURL: String
}

struct DelayCertificateRow {
    let lineCode: String
    let lineName: String
    let slots: [DelayCertificateSlot]
}

struct StationInfo: Codable, Equatable {
    let code: String
    let name: String
    let reading: String
    let prefecture: String
    let lines: [String]

    var timetableListURL: String {
        return "https://timetables.jreast.co.jp/timetable/list\(code).html"
    }

    var stationMapURL: String {
        return "https://www.jreast.co.jp/estation/stations/\(code).html"
    }

    var stationInfoURL: String {
        return "https://www.jreast.co.jp/estation/station/info.aspx?StationCd=\(code)"
    }
}

struct StationLineDirection {
    let category: String // 新幹線 / 在来線
    let lineName: String
    let direction: String
    let weekdayURL: String?
    let holidayURL: String?
}

struct TimetableEntry {
    let hour: Int
    let minute: Int
    let trainMark: String
    let destMark: String
    let miscMark: String
    let colorClass: String // txt_red, txt_blue, txt_green, txt_black
    let trainDetailURL: String?

    var totalMinutes: Int {
        let adjustedHour = hour < 3 ? hour + 24 : hour
        return adjustedHour * 60 + minute
    }
}

struct TimetableData {
    let title: String
    let stationName: String
    let lineDirection: String
    let isHoliday: Bool
    let entriesByHour: [(hour: Int, entries: [TimetableEntry])]
    let trainLegend: [String: String]
    let destLegend: [String: String]
    let miscLegend: [String]

    func trainName(for mark: String) -> String {
        if mark.isEmpty { return trainLegend["無印"] ?? "普通" }
        return trainLegend[mark] ?? mark
    }

    func destinationName(for mark: String) -> String {
        if mark.isEmpty || mark == "無印" {
            return destLegend["無印"] ?? ""
        }
        return destLegend[mark] ?? mark
    }
}

struct TrainStopItem {
    let stationName: String
    let arrivalTime: String
    let departureTime: String
    let platform: String
    let stationCode: String?
}

struct TrainStopDetail {
    let title: String
    let trainType: String
    let trainName: String
    let trainNumber: String
    let facilities: [String]
    let stops: [TrainStopItem]
}

enum RouteTimeType: Int, Codable {
    case departure = 1
    case arrival = 4
    case firstTrain = 3
    case lastTrain = 2

    var title: String {
        switch self {
        case .departure: return "出発"
        case .arrival: return "到着"
        case .firstTrain: return "始発"
        case .lastTrain: return "終電"
        }
    }
}

enum RouteSortOrder: Int, Codable {
    case fastest = 0
    case cheapest = 1
    case fewestTransfers = 2

    var title: String {
        switch self {
        case .fastest: return "到着が早い"
        case .cheapest: return "料金が安い"
        case .fewestTransfers: return "乗換が少ない"
        }
    }
}

struct RouteSearchQuery: Codable, Equatable {
    let from: String
    let to: String
    let via: String
    let timeType: RouteTimeType
    let sortOrder: RouteSortOrder
    let useIC: Bool
}

struct RouteStop {
    let name: String
    let departureTime: String
}

struct RouteLeg {
    let fromStation: String
    let toStation: String
    let departureTime: String
    let arrivalTime: String
    let lineName: String
    let destination: String
    let departurePlatform: String
    let arrivalPlatform: String
    let fareText: String
    let expFareText: String
    let isWalk: Bool
    let isFirstStation: Bool
    let walkNote: String
    let lineColorHex: String?
    let stops: [RouteStop]
}

struct FavoriteRouteItem: Codable, Equatable {
    let from: String
    let to: String
    let via: String
    let lineSummary: String
    let useIC: Bool
    let sortOrder: RouteSortOrder
}

struct RouteResult {
    let index: Int
    let departureTime: String
    let arrivalTime: String
    let totalTime: String
    let totalPrice: String
    let transferCount: Int
    let distance: String
    let isFast: Bool
    let isCheap: Bool
    let isEasy: Bool
    let commuterPasses: [(months: String, price: String)]
    let legs: [RouteLeg]
}
