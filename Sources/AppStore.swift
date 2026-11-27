import Foundation

final class AppStore {
    static let shared = AppStore()
    static let favoritesDidChangeNotification = Notification.Name("JREastAppFavoritesDidChange")

    private let defaults = UserDefaults.standard
    private let favLinesKey = "jreast.favoriteLineIds"
    private let myStationsKey = "jreast.myStations"
    private let recentRoutesKey = "jreast.recentRoutes"
    private let favoriteRoutesKey = "jreast.favoriteRoutes"
    private let autoRefreshKey = "jreast.autoRefreshSeconds"

    static let majorStations: [StationInfo] = [
        StationInfo(code: "1039", name: "東京", reading: "とうきょう", prefecture: "東京都", lines: ["山手線", "中央線", "京浜東北線", "東海道線", "新幹線"]),
        StationInfo(code: "0866", name: "新宿", reading: "しんじゅく", prefecture: "東京都", lines: ["山手線", "中央線", "埼京線", "湘南新宿ライン"]),
        StationInfo(code: "0808", name: "渋谷", reading: "しぶや", prefecture: "東京都", lines: ["山手線", "埼京線", "湘南新宿ライン"]),
        StationInfo(code: "0108", name: "池袋", reading: "いけぶくろ", prefecture: "東京都", lines: ["山手線", "埼京線", "湘南新宿ライン"]),
        StationInfo(code: "0788", name: "品川", reading: "しながわ", prefecture: "東京都", lines: ["山手線", "京浜東北線", "東海道線", "横須賀線"]),
        StationInfo(code: "0204", name: "上野", reading: "うえの", prefecture: "東京都", lines: ["山手線", "京浜東北線", "宇都宮線", "高崎線", "常磐線", "新幹線"]),
        StationInfo(code: "1638", name: "横浜", reading: "よこはま", prefecture: "神奈川県", lines: ["東海道線", "京浜東北線", "横須賀線", "湘南新宿ライン"]),
        StationInfo(code: "0350", name: "大宮", reading: "おおみや", prefecture: "埼玉県", lines: ["京浜東北線", "宇都宮線", "高崎線", "埼京線", "新幹線"]),
        StationInfo(code: "0989", name: "千葉", reading: "ちば", prefecture: "千葉県", lines: ["総武線", "総武快速線", "内房線", "外房線"]),
        StationInfo(code: "1227", name: "八王子", reading: "はちおうじ", prefecture: "東京都", lines: ["中央線", "横浜線", "八高線"]),
        StationInfo(code: "0934", name: "高崎", reading: "たかさき", prefecture: "群馬県", lines: ["高崎線", "上越線", "両毛線", "新幹線"]),
        StationInfo(code: "0248", name: "宇都宮", reading: "うつのみや", prefecture: "栃木県", lines: ["宇都宮線", "日光線", "東北新幹線"]),
        StationInfo(code: "1471", name: "水戸", reading: "みと", prefecture: "茨城県", lines: ["常磐線", "水郡線"]),
        StationInfo(code: "0913", name: "仙台", reading: "せんだい", prefecture: "宮城県", lines: ["東北本線", "仙山線", "仙石線", "東北新幹線"]),
        StationInfo(code: "1137", name: "新潟", reading: "にいがた", prefecture: "新潟県", lines: ["信越本線", "白新線", "越後線", "上越新幹線"]),
        StationInfo(code: "1105", name: "長野", reading: "ながの", prefecture: "長野県", lines: ["信越本線", "篠ノ井線", "北陸新幹線"])
    ]

    var autoRefreshSeconds: Int {
        get { defaults.integer(forKey: autoRefreshKey) }
        set { defaults.set(newValue, forKey: autoRefreshKey) }
    }

    // MARK: - Favorite Lines
    var favoriteLineIds: [String] {
        get { defaults.stringArray(forKey: favLinesKey) ?? [] }
        set {
            defaults.set(newValue, forKey: favLinesKey)
            NotificationCenter.default.post(name: AppStore.favoritesDidChangeNotification, object: nil)
        }
    }

    func isFavoriteLine(_ id: String) -> Bool {
        return favoriteLineIds.contains(id)
    }

    func toggleFavoriteLine(_ id: String) {
        var list = favoriteLineIds
        if let idx = list.firstIndex(of: id) {
            list.remove(at: idx)
        } else {
            list.insert(id, at: 0)
        }
        favoriteLineIds = list
    }

    // MARK: - My Stations
    var myStations: [StationInfo] {
        get {
            guard let data = defaults.data(forKey: myStationsKey),
                  let list = try? JSONDecoder().decode([StationInfo].self, from: data) else {
                return []
            }
            return list
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: myStationsKey)
                NotificationCenter.default.post(name: AppStore.favoritesDidChangeNotification, object: nil)
            }
        }
    }

    func isMyStation(_ code: String) -> Bool {
        return myStations.contains(where: { $0.code == code })
    }

    func toggleMyStation(_ station: StationInfo) {
        var list = myStations
        if let idx = list.firstIndex(where: { $0.code == station.code }) {
            list.remove(at: idx)
        } else {
            list.insert(station, at: 0)
        }
        myStations = list
    }

    // MARK: - Recent Routes
    var recentRoutes: [RouteSearchQuery] {
        get {
            guard let data = defaults.data(forKey: recentRoutesKey),
                  let list = try? JSONDecoder().decode([RouteSearchQuery].self, from: data) else {
                return []
            }
            return list
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: recentRoutesKey)
            }
        }
    }

    func addRecentRoute(_ query: RouteSearchQuery) {
        var list = recentRoutes.filter { !($0.from == query.from && $0.to == query.to && $0.via == query.via) }
        list.insert(query, at: 0)
        if list.count > 15 { list = Array(list.prefix(15)) }
        recentRoutes = list
    }

    // MARK: - Favorite Routes (よく見る検索)
    var favoriteRoutes: [FavoriteRouteItem] {
        get {
            guard let data = defaults.data(forKey: favoriteRoutesKey),
                  let list = try? JSONDecoder().decode([FavoriteRouteItem].self, from: data) else {
                return []
            }
            return list
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: favoriteRoutesKey)
                NotificationCenter.default.post(name: AppStore.favoritesDidChangeNotification, object: nil)
            }
        }
    }

    func isFavoriteRoute(from: String, to: String, via: String) -> Bool {
        return favoriteRoutes.contains(where: { $0.from == from && $0.to == to && $0.via == via })
    }

    func toggleFavoriteRoute(_ item: FavoriteRouteItem) {
        var list = favoriteRoutes
        if let idx = list.firstIndex(where: { $0.from == item.from && $0.to == item.to && $0.via == item.via }) {
            list.remove(at: idx)
        } else {
            list.insert(item, at: 0)
            if list.count > 10 { list = Array(list.prefix(10)) }
        }
        favoriteRoutes = list
    }

    func removeFavoriteRoute(at index: Int) {
        var list = favoriteRoutes
        guard index >= 0 && index < list.count else { return }
        list.remove(at: index)
        favoriteRoutes = list
    }

    func removeRecentRoute(at index: Int) {
        var list = recentRoutes
        guard index >= 0 && index < list.count else { return }
        list.remove(at: index)
        recentRoutes = list
    }

    func clearHistory() {
        recentRoutes = []
    }

    func clearAllFavorites() {
        favoriteLineIds = []
        myStations = []
        favoriteRoutes = []
    }
}
