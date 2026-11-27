import UIKit

final class StationSearchViewController: UIViewController, UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate {
    private let searchBar = UISearchBar()
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let spinner = UIActivityIndicatorView(style: .gray)

    private var isSearching = false
    private var searchResults: [StationInfo] = []
    private var searchWorkItem: DispatchWorkItem?

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "駅・時刻表"

        setupUI()
        applyTheme()

        NotificationCenter.default.addObserver(self, selector: #selector(applyTheme), name: Theme.didChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(reloadTable), name: AppStore.favoritesDidChangeNotification, object: nil)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        tableView.reloadData()
    }

    private func setupUI() {
        searchBar.placeholder = "駅名を検索（漢字・ひらがな・カタカナ）"
        searchBar.delegate = self
        searchBar.searchBarStyle = .minimal
        searchBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(searchBar)

        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.dataSource = self
        tableView.delegate = self
        tableView.keyboardDismissMode = .onDrag
        tableView.tableFooterView = UIView()
        view.addSubview(tableView)

        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.hidesWhenStopped = true
        view.addSubview(spinner)

        NSLayoutConstraint.activate([
            searchBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            searchBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            searchBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            tableView.topAnchor.constraint(equalTo: searchBar.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            spinner.centerXAnchor.constraint(equalTo: tableView.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: tableView.centerYAnchor)
        ])
    }

    @objc private func applyTheme() {
        view.backgroundColor = Theme.background
        searchBar.barTintColor = Theme.surface
        searchBar.tintColor = Theme.accent
        searchBar.keyboardAppearance = Theme.isDark ? .dark : .default
        if let tf = searchBar.value(forKey: "searchField") as? UITextField {
            tf.textColor = Theme.textPrimary
            tf.backgroundColor = Theme.inputBackground
        }
        tableView.backgroundColor = Theme.background
        tableView.separatorColor = Theme.separator
        tableView.reloadData()
    }

    @objc private func reloadTable() {
        tableView.reloadData()
    }

    // MARK: - UISearchBarDelegate
    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
        searchWorkItem?.cancel()
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty {
            isSearching = false
            searchResults = []
            spinner.stopAnimating()
            tableView.reloadData()
            return
        }
        let work = DispatchWorkItem { [weak self] in
            self?.runSearch(query: q)
        }
        searchWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
    }

    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
        let q = (searchBar.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !q.isEmpty {
            runSearch(query: q)
        }
    }

    private func runSearch(query: String) {
        isSearching = true
        spinner.startAnimating()
        TimetableService.shared.searchStations(query: query) { [weak self] result in
            guard let self = self else { return }
            self.spinner.stopAnimating()
            switch result {
            case .success(let list):
                self.searchResults = list
            case .failure:
                self.searchResults = AppStore.majorStations.filter {
                    $0.name.contains(query) || $0.reading.contains(query)
                }
            }
            self.tableView.reloadData()
        }
    }

    // MARK: - TableView
    func numberOfSections(in tableView: UITableView) -> Int {
        if isSearching { return 1 }
        return AppStore.shared.myStations.isEmpty ? 1 : 2
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        if isSearching {
            return searchResults.isEmpty ? "該当する駅が見つかりませんでした" : "検索結果（\(searchResults.count)件）"
        }
        let hasMy = !AppStore.shared.myStations.isEmpty
        if hasMy && section == 0 { return "★ My駅" }
        return "主要駅（JR東日本）"
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if isSearching { return searchResults.count }
        let my = AppStore.shared.myStations
        if !my.isEmpty && section == 0 { return my.count }
        return AppStore.majorStations.count
    }

    private func station(at indexPath: IndexPath) -> StationInfo {
        if isSearching { return searchResults[indexPath.row] }
        let my = AppStore.shared.myStations
        if !my.isEmpty && indexPath.section == 0 { return my[indexPath.row] }
        return AppStore.majorStations[indexPath.row]
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let id = "StationCell"
        let cell = tableView.dequeueReusableCell(withIdentifier: id) ?? UITableViewCell(style: .subtitle, reuseIdentifier: id)
        let st = station(at: indexPath)
        cell.backgroundColor = Theme.surface
        cell.accessoryType = .disclosureIndicator
        let readingPart = st.reading.isEmpty ? "" : "（\(st.reading)）"
        let star = AppStore.shared.isMyStation(st.code) ? "★ " : ""
        cell.textLabel?.text = "\(star)\(st.name)駅\(readingPart)"
        cell.textLabel?.textColor = Theme.textPrimary
        cell.textLabel?.font = UIFont.boldSystemFont(ofSize: 15)

        let lineSummary = st.lines.prefix(5).joined(separator: " / ")
        let pref = st.prefecture.isEmpty ? "" : "[\(st.prefecture)] "
        cell.detailTextLabel?.text = "\(pref)\(lineSummary)"
        cell.detailTextLabel?.textColor = Theme.textSecondary
        cell.detailTextLabel?.font = UIFont.systemFont(ofSize: 12)
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        searchBar.resignFirstResponder()
        let st = station(at: indexPath)
        navigationController?.pushViewController(StationDetailViewController(station: st), animated: true)
    }

    func tableView(_ tableView: UITableView, willDisplayHeaderView view: UIView, forSection section: Int) {
        if let header = view as? UITableViewHeaderFooterView {
            header.contentView.backgroundColor = Theme.surfaceSecondary
            header.textLabel?.textColor = Theme.textSecondary
            header.textLabel?.font = UIFont.boldSystemFont(ofSize: 12)
        }
    }
}

final class StationDetailViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let station: StationInfo
    private var sections: [(category: String, items: [StationLineDirection])] = []
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let spinner = UIActivityIndicatorView(style: .gray)
    private var favBarButton: UIBarButtonItem!

    init(station: StationInfo) {
        self.station = station
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "\(station.name)駅"
        view.backgroundColor = Theme.background

        favBarButton = UIBarButtonItem(image: VectorIcons.starIcon(filled: AppStore.shared.isMyStation(station.code)), style: .plain, target: self, action: #selector(toggleMyStation))
        let mapBtn = UIBarButtonItem(title: "構内図", style: .plain, target: self, action: #selector(openStationMap))
        navigationItem.rightBarButtonItems = [mapBtn, favBarButton]

        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.dataSource = self
        tableView.delegate = self
        tableView.backgroundColor = Theme.background
        tableView.separatorColor = Theme.separator
        tableView.tableFooterView = UIView()
        view.addSubview(tableView)

        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.startAnimating()
        view.addSubview(spinner)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])

        loadDirections()
    }

    @objc private func toggleMyStation() {
        AppStore.shared.toggleMyStation(station)
        favBarButton.image = VectorIcons.starIcon(filled: AppStore.shared.isMyStation(station.code))
    }

    @objc private func openStationMap() {
        guard let url = URL(string: station.stationMapURL) else { return }
        navigationController?.pushViewController(WebViewerViewController(url: url, title: "\(station.name)駅 構内図"), animated: true)
    }

    private func loadDirections() {
        TimetableService.shared.fetchStationDirections(station: station) { [weak self] result in
            guard let self = self else { return }
            self.spinner.stopAnimating()
            switch result {
            case .success(let list):
                var order: [String] = []
                var grouped: [String: [StationLineDirection]] = [:]
                for d in list {
                    if grouped[d.category] == nil {
                        order.append(d.category)
                        grouped[d.category] = []
                    }
                    grouped[d.category]?.append(d)
                }
                self.sections = order.compactMap { cat in
                    guard let arr = grouped[cat] else { return nil }
                    return (category: cat, items: arr)
                }
                self.tableView.reloadData()
            case .failure(let err):
                let ac = UIAlertController(title: "取得エラー", message: err.localizedDescription, preferredStyle: .alert)
                ac.addAction(UIAlertAction(title: "OK", style: .default))
                self.present(ac, animated: true)
            }
        }
    }

    func numberOfSections(in tableView: UITableView) -> Int {
        return sections.count
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        return sections[section].category
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return sections[section].items.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let id = "DirectionCell"
        let cell = tableView.dequeueReusableCell(withIdentifier: id) ?? UITableViewCell(style: .subtitle, reuseIdentifier: id)
        let dir = sections[indexPath.section].items[indexPath.row]
        cell.backgroundColor = Theme.surface
        cell.accessoryType = .disclosureIndicator
        cell.textLabel?.text = dir.lineName
        cell.textLabel?.textColor = Theme.textPrimary
        cell.textLabel?.font = UIFont.boldSystemFont(ofSize: 15)
        cell.detailTextLabel?.text = dir.direction
        cell.detailTextLabel?.textColor = Theme.textSecondary
        cell.detailTextLabel?.numberOfLines = 2
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let dir = sections[indexPath.section].items[indexPath.row]
        let vc = TimetableViewController(station: station, direction: dir)
        navigationController?.pushViewController(vc, animated: true)
    }

    func tableView(_ tableView: UITableView, willDisplayHeaderView view: UIView, forSection section: Int) {
        if let header = view as? UITableViewHeaderFooterView {
            header.contentView.backgroundColor = Theme.surfaceSecondary
            header.textLabel?.textColor = Theme.textSecondary
            header.textLabel?.font = UIFont.boldSystemFont(ofSize: 12)
        }
    }
}
