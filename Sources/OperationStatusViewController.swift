import UIKit

final class OperationStatusViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private enum FilterMode: Int {
        case all = 0
        case abnormal = 1
        case favorites = 2
    }

    private var selectedArea: TrainArea = .kanto
    private var filterMode: FilterMode = .all
    private var areaSummaries: [TrainArea: AreaSummary] = [:]
    private var itemsByArea: [TrainArea: [LineStatusItem]] = [:]
    private var updatedAtText: String = "読み込み中..."
    private var displayedSections: [(title: String, items: [LineStatusItem])] = []
    private var autoRefreshTimer: Timer?

    private let headerContainer = UIView()
    private let areaStack = UIStackView()
    private var areaButtons: [TrainArea: UIButton] = [:]
    private let filterControl = UISegmentedControl(items: ["すべて", "遅延・見合わせ", "よく見る"])
    private let statusBarLabel = UILabel()
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let refreshControl = UIRefreshControl()
    private let emptyLabel = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "運行情報"
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "遅延証明書", style: .plain, target: self, action: #selector(openDelayCertificates))
        navigationItem.leftBarButtonItem = UIBarButtonItem(barButtonSystemItem: .refresh, target: self, action: #selector(reloadData))

        setupUI()
        applyTheme()
        reloadData()

        NotificationCenter.default.addObserver(self, selector: #selector(applyTheme), name: Theme.didChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(favoritesChanged), name: AppStore.favoritesDidChangeNotification, object: nil)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        configureAutoRefreshTimer()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        autoRefreshTimer?.invalidate()
        autoRefreshTimer = nil
    }

    private func configureAutoRefreshTimer() {
        autoRefreshTimer?.invalidate()
        let secs = AppStore.shared.autoRefreshSeconds
        if secs > 0 {
            autoRefreshTimer = Timer.scheduledTimer(withTimeInterval: TimeInterval(secs), repeats: true) { [weak self] _ in
                self?.reloadData()
            }
        }
    }

    private func setupUI() {
        headerContainer.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(headerContainer)

        areaStack.axis = .horizontal
        areaStack.distribution = .fillEqually
        areaStack.spacing = 4
        areaStack.translatesAutoresizingMaskIntoConstraints = false
        headerContainer.addSubview(areaStack)

        for area in TrainArea.allCases {
            let btn = UIButton(type: .system)
            btn.setTitle(area.title, for: .normal)
            btn.titleLabel?.font = UIFont.boldSystemFont(ofSize: 12)
            btn.layer.cornerRadius = 6
            btn.layer.borderWidth = 1
            btn.tag = TrainArea.allCases.firstIndex(of: area) ?? 0
            btn.addTarget(self, action: #selector(areaTapped(_:)), for: .touchUpInside)
            areaButtons[area] = btn
            areaStack.addArrangedSubview(btn)
        }

        filterControl.selectedSegmentIndex = 0
        filterControl.addTarget(self, action: #selector(filterChanged), for: .valueChanged)
        filterControl.translatesAutoresizingMaskIntoConstraints = false
        headerContainer.addSubview(filterControl)

        statusBarLabel.font = UIFont.systemFont(ofSize: 11)
        statusBarLabel.text = updatedAtText
        statusBarLabel.translatesAutoresizingMaskIntoConstraints = false
        headerContainer.addSubview(statusBarLabel)

        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = 58
        tableView.tableFooterView = UIView()
        tableView.register(LineStatusCell.self, forCellReuseIdentifier: LineStatusCell.reuseId)
        refreshControl.addTarget(self, action: #selector(reloadData), for: .valueChanged)
        tableView.refreshControl = refreshControl
        view.addSubview(tableView)

        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 0
        emptyLabel.font = UIFont.systemFont(ofSize: 14)
        emptyLabel.isHidden = true
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(emptyLabel)

        NSLayoutConstraint.activate([
            headerContainer.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            headerContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            headerContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            areaStack.topAnchor.constraint(equalTo: headerContainer.topAnchor, constant: 8),
            areaStack.leadingAnchor.constraint(equalTo: headerContainer.leadingAnchor, constant: 8),
            areaStack.trailingAnchor.constraint(equalTo: headerContainer.trailingAnchor, constant: -8),
            areaStack.heightAnchor.constraint(equalToConstant: 32),

            filterControl.topAnchor.constraint(equalTo: areaStack.bottomAnchor, constant: 8),
            filterControl.leadingAnchor.constraint(equalTo: headerContainer.leadingAnchor, constant: 8),
            filterControl.trailingAnchor.constraint(equalTo: headerContainer.trailingAnchor, constant: -8),
            filterControl.heightAnchor.constraint(equalToConstant: 28),

            statusBarLabel.topAnchor.constraint(equalTo: filterControl.bottomAnchor, constant: 6),
            statusBarLabel.leadingAnchor.constraint(equalTo: headerContainer.leadingAnchor, constant: 12),
            statusBarLabel.trailingAnchor.constraint(equalTo: headerContainer.trailingAnchor, constant: -12),
            statusBarLabel.bottomAnchor.constraint(equalTo: headerContainer.bottomAnchor, constant: -6),

            tableView.topAnchor.constraint(equalTo: headerContainer.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            emptyLabel.centerXAnchor.constraint(equalTo: tableView.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: tableView.centerYAnchor),
            emptyLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            emptyLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24)
        ])
    }

    @objc private func applyTheme() {
        view.backgroundColor = Theme.background
        headerContainer.backgroundColor = Theme.surface
        tableView.backgroundColor = Theme.background
        tableView.separatorColor = Theme.separator
        statusBarLabel.textColor = Theme.textSecondary
        emptyLabel.textColor = Theme.textSecondary
        filterControl.tintColor = Theme.accent
        updateAreaButtonsAppearance()
        tableView.reloadData()
    }

    private func updateAreaButtonsAppearance() {
        for area in TrainArea.allCases {
            guard let btn = areaButtons[area] else { continue }
            let isSelected = (area == selectedArea)
            let summary = areaSummaries[area]
            let hasIssue = summary?.status.isAbnormal ?? false
            let dot = hasIssue ? "●" : ""
            btn.setTitle("\(dot)\(area.title)", for: .normal)
            if isSelected {
                btn.backgroundColor = Theme.accent
                btn.setTitleColor(.white, for: .normal)
                btn.layer.borderColor = Theme.accent.cgColor
            } else {
                btn.backgroundColor = Theme.surfaceSecondary
                let color: UIColor = hasIssue ? (summary?.status.color ?? Theme.statusDelay) : Theme.textPrimary
                btn.setTitleColor(color, for: .normal)
                btn.layer.borderColor = Theme.separator.cgColor
            }
        }
    }

    @objc private func areaTapped(_ sender: UIButton) {
        let areas = TrainArea.allCases
        guard sender.tag >= 0 && sender.tag < areas.count else { return }
        selectedArea = areas[sender.tag]
        updateAreaButtonsAppearance()
        if itemsByArea[selectedArea] == nil {
            loadArea(selectedArea)
        } else {
            rebuildDisplayedSections()
        }
    }

    @objc private func filterChanged() {
        filterMode = FilterMode(rawValue: filterControl.selectedSegmentIndex) ?? .all
        rebuildDisplayedSections()
    }

    @objc private func favoritesChanged() {
        rebuildDisplayedSections()
    }

    @objc private func openDelayCertificates() {
        navigationController?.pushViewController(DelayCertificateViewController(), animated: true)
    }

    @objc private func reloadData() {
        statusBarLabel.text = "最新情報を取得中..."
        TrainInfoService.shared.fetchAreaSummaries { [weak self] summaries in
            guard let self = self else { return }
            for s in summaries {
                self.areaSummaries[s.area] = s
            }
            self.updateAreaButtonsAppearance()
        }
        loadArea(selectedArea)
    }

    private func loadArea(_ area: TrainArea) {
        TrainInfoService.shared.fetchAreaStatus(area: area) { [weak self] result in
            guard let self = self else { return }
            self.refreshControl.endRefreshing()
            switch result {
            case .success(let payload):
                self.itemsByArea[area] = payload.items
                let abnormalCount = payload.items.filter { $0.statusKind.isAbnormal }.count
                let suffix = abnormalCount > 0 ? "（遅延・見合わせ等 \(abnormalCount)路線）" : "（全路線 平常運転）"
                self.updatedAtText = payload.updatedAt.isEmpty ? suffix : "\(payload.updatedAt) \(suffix)"
                self.statusBarLabel.text = self.updatedAtText
                self.rebuildDisplayedSections()
            case .failure(let err):
                self.statusBarLabel.text = "取得エラー: \(err.localizedDescription)"
                self.rebuildDisplayedSections()
            }
        }
    }

    private func rebuildDisplayedSections() {
        let rawItems = itemsByArea[selectedArea] ?? []
        let favIds = Set(AppStore.shared.favoriteLineIds)
        var sections: [(title: String, items: [LineStatusItem])] = []

        switch filterMode {
        case .all:
            let favItems = rawItems.filter { favIds.contains($0.id) }
            if !favItems.isEmpty {
                sections.append((title: "★ よく見る路線", items: favItems))
            }
            var order: [String] = []
            var grouped: [String: [LineStatusItem]] = [:]
            for item in rawItems {
                if grouped[item.sectionName] == nil {
                    order.append(item.sectionName)
                    grouped[item.sectionName] = []
                }
                grouped[item.sectionName]?.append(item)
            }
            for sec in order {
                if let list = grouped[sec], !list.isEmpty {
                    sections.append((title: sec, items: list))
                }
            }
        case .abnormal:
            let abnormal = rawItems.filter { $0.statusKind.isAbnormal }
            if !abnormal.isEmpty {
                sections.append((title: "\(selectedArea.fullTitle) 遅延・運転見合わせ・お知らせ", items: abnormal))
            }
        case .favorites:
            let allLoaded = itemsByArea.values.flatMap { $0 }
            var unique: [LineStatusItem] = []
            var seen = Set<String>()
            for item in allLoaded where favIds.contains(item.id) {
                if !seen.contains(item.id) {
                    seen.insert(item.id)
                    unique.append(item)
                }
            }
            if !unique.isEmpty {
                sections.append((title: "★ よく見る路線", items: unique))
            }
        }

        displayedSections = sections
        tableView.reloadData()

        if sections.isEmpty {
            emptyLabel.isHidden = false
            switch filterMode {
            case .all:
                emptyLabel.text = "運行情報を読み込み中、または取得できませんでした。\n下に引っ張って更新してください。"
            case .abnormal:
                emptyLabel.text = "\(selectedArea.fullTitle)に遅延・運転見合わせはありません。\n平常どおり運転しています。"
            case .favorites:
                emptyLabel.text = "よく見る路線が未登録です。\n各路線の ☆ をタップして登録できます。"
            }
        } else {
            emptyLabel.isHidden = true
        }
    }

    // MARK: - UITableViewDataSource / Delegate
    func numberOfSections(in tableView: UITableView) -> Int {
        return displayedSections.count
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        return displayedSections[section].title
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return displayedSections[section].items.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: LineStatusCell.reuseId, for: indexPath) as! LineStatusCell
        let item = displayedSections[indexPath.section].items[indexPath.row]
        let isFav = AppStore.shared.isFavoriteLine(item.id)
        cell.configure(with: item, isFavorite: isFav)
        cell.onToggleFavorite = {
            AppStore.shared.toggleFavoriteLine(item.id)
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let item = displayedSections[indexPath.section].items[indexPath.row]
        let detailVC = LineDetailViewController(item: item)
        navigationController?.pushViewController(detailVC, animated: true)
    }

    func tableView(_ tableView: UITableView, willDisplayHeaderView view: UIView, forSection section: Int) {
        if let header = view as? UITableViewHeaderFooterView {
            header.contentView.backgroundColor = Theme.surfaceSecondary
            header.textLabel?.textColor = Theme.textSecondary
            header.textLabel?.font = UIFont.boldSystemFont(ofSize: 12)
        }
    }
}

final class LineStatusCell: UITableViewCell {
    static let reuseId = "LineStatusCell"
    var onToggleFavorite: (() -> Void)?

    private let codeBadge = UILabel()
    private let nameLabel = UILabel()
    private let statusBadge = UILabel()
    private let starButton = UIButton(type: .system)

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        accessoryType = .disclosureIndicator

        codeBadge.font = UIFont.boldSystemFont(ofSize: 11)
        codeBadge.textAlignment = .center
        codeBadge.textColor = .white
        codeBadge.layer.cornerRadius = 6
        codeBadge.clipsToBounds = true
        codeBadge.translatesAutoresizingMaskIntoConstraints = false

        nameLabel.font = UIFont.systemFont(ofSize: 15, weight: .medium)
        nameLabel.lineBreakMode = .byTruncatingTail
        nameLabel.translatesAutoresizingMaskIntoConstraints = false

        statusBadge.font = UIFont.boldSystemFont(ofSize: 11)
        statusBadge.textAlignment = .center
        statusBadge.textColor = .white
        statusBadge.layer.cornerRadius = 5
        statusBadge.clipsToBounds = true
        statusBadge.translatesAutoresizingMaskIntoConstraints = false

        starButton.addTarget(self, action: #selector(starTapped), for: .touchUpInside)
        starButton.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(starButton)
        contentView.addSubview(codeBadge)
        contentView.addSubview(nameLabel)
        contentView.addSubview(statusBadge)

        NSLayoutConstraint.activate([
            starButton.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 6),
            starButton.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            starButton.widthAnchor.constraint(equalToConstant: 30),
            starButton.heightAnchor.constraint(equalToConstant: 36),

            codeBadge.leadingAnchor.constraint(equalTo: starButton.trailingAnchor, constant: 4),
            codeBadge.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            codeBadge.widthAnchor.constraint(equalToConstant: 28),
            codeBadge.heightAnchor.constraint(equalToConstant: 24),

            nameLabel.leadingAnchor.constraint(equalTo: codeBadge.trailingAnchor, constant: 8),
            nameLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            nameLabel.trailingAnchor.constraint(lessThanOrEqualTo: statusBadge.leadingAnchor, constant: -6),

            statusBadge.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -4),
            statusBadge.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            statusBadge.widthAnchor.constraint(greaterThanOrEqualToConstant: 64),
            statusBadge.heightAnchor.constraint(equalToConstant: 24)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(with item: LineStatusItem, isFavorite: Bool) {
        backgroundColor = Theme.surface
        contentView.backgroundColor = Theme.surface
        nameLabel.textColor = Theme.textPrimary
        nameLabel.text = item.lineName

        let badgeColor = Theme.lineColor(forCode: item.lineCode, name: item.lineName)
        codeBadge.backgroundColor = badgeColor
        codeBadge.text = item.lineCode.isEmpty ? "JR" : item.lineCode

        statusBadge.backgroundColor = item.statusKind.color
        statusBadge.text = " \(item.statusText) "

        starButton.setImage(VectorIcons.starIcon(filled: isFavorite, size: 18), for: .normal)
        starButton.tintColor = isFavorite ? UIColor(hex: 0xF5B400) : Theme.textSecondary
    }

    @objc private func starTapped() {
        onToggleFavorite?()
    }
}
