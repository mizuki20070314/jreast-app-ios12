import UIKit

// MARK: - Search Results (Android JR East SkewScroll Vertical Column Comparison + List Toggle)
final class RouteResultsViewController: UIViewController, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout, UITableViewDataSource, UITableViewDelegate {
    private var query: RouteSearchQuery
    private var searchDate: Date
    private var routes: [RouteResult]
    private var isColumnMode = true

    private let headerView = UIView()
    private let stationsLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let headerSep = UIView()

    private var collectionView: UICollectionView!
    private let listTableView = UITableView(frame: .zero, style: .plain)

    private let bottomBar = UIView()
    private let prevButton = UIButton(type: .system)
    private let sortControl = UISegmentedControl(items: ["早い", "安い", "乗換少"])
    private let nextButton = UIButton(type: .system)
    private let loadingOverlay = UIActivityIndicatorView(style: .gray)

    private let headerDateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = Locale(identifier: "ja_JP")
        df.timeZone = TimeZone(identifier: "Asia/Tokyo")
        df.dateFormat = "M/d(E) HH:mm"
        return df
    }()

    init(query: RouteSearchQuery, searchDate: Date, routes: [RouteResult]) {
        self.query = query
        self.searchDate = searchDate
        self.routes = routes
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "検索結果"
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "リスト表示", style: .plain, target: self, action: #selector(toggleDisplayMode))

        setupHeader()
        setupCollectionView()
        setupListTableView()
        setupBottomBar()
        setupLoading()
        applyTheme()
        updateHeaderText()
    }

    private func setupHeader() {
        headerView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(headerView)

        stationsLabel.font = UIFont.boldSystemFont(ofSize: 16)
        stationsLabel.textAlignment = .center
        stationsLabel.translatesAutoresizingMaskIntoConstraints = false

        subtitleLabel.font = UIFont.systemFont(ofSize: 12)
        subtitleLabel.textAlignment = .center
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false

        headerSep.translatesAutoresizingMaskIntoConstraints = false

        headerView.addSubview(stationsLabel)
        headerView.addSubview(subtitleLabel)
        headerView.addSubview(headerSep)

        NSLayoutConstraint.activate([
            headerView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            headerView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            headerView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            stationsLabel.topAnchor.constraint(equalTo: headerView.topAnchor, constant: 8),
            stationsLabel.leadingAnchor.constraint(equalTo: headerView.leadingAnchor, constant: 12),
            stationsLabel.trailingAnchor.constraint(equalTo: headerView.trailingAnchor, constant: -12),

            subtitleLabel.topAnchor.constraint(equalTo: stationsLabel.bottomAnchor, constant: 3),
            subtitleLabel.leadingAnchor.constraint(equalTo: headerView.leadingAnchor, constant: 12),
            subtitleLabel.trailingAnchor.constraint(equalTo: headerView.trailingAnchor, constant: -12),
            subtitleLabel.bottomAnchor.constraint(equalTo: headerView.bottomAnchor, constant: -8),

            headerSep.leadingAnchor.constraint(equalTo: headerView.leadingAnchor),
            headerSep.trailingAnchor.constraint(equalTo: headerView.trailingAnchor),
            headerSep.bottomAnchor.constraint(equalTo: headerView.bottomAnchor),
            headerSep.heightAnchor.constraint(equalToConstant: 0.5)
        ])
    }

    private func setupCollectionView() {
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .horizontal
        layout.minimumLineSpacing = 4
        layout.sectionInset = UIEdgeInsets(top: 10, left: 8, bottom: 10, right: 8)

        collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.showsHorizontalScrollIndicator = true
        collectionView.alwaysBounceHorizontal = true
        collectionView.register(SkewRouteColumnCell.self, forCellWithReuseIdentifier: SkewRouteColumnCell.reuseId)
        view.addSubview(collectionView)
    }

    private func setupListTableView() {
        listTableView.translatesAutoresizingMaskIntoConstraints = false
        listTableView.dataSource = self
        listTableView.delegate = self
        listTableView.separatorStyle = .none
        listTableView.rowHeight = UITableView.automaticDimension
        listTableView.estimatedRowHeight = 108
        listTableView.isHidden = true
        listTableView.register(RouteSummaryCell.self, forCellReuseIdentifier: RouteSummaryCell.reuseId)
        view.addSubview(listTableView)
    }

    private func setupBottomBar() {
        bottomBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(bottomBar)

        let topBorder = UIView()
        topBorder.backgroundColor = Theme.separator
        topBorder.translatesAutoresizingMaskIntoConstraints = false
        bottomBar.addSubview(topBorder)

        prevButton.setTitle("◀ 15分前", for: .normal)
        prevButton.titleLabel?.font = UIFont.boldSystemFont(ofSize: 12)
        prevButton.addTarget(self, action: #selector(searchEarlier), for: .touchUpInside)

        nextButton.setTitle("15分後 ▶", for: .normal)
        nextButton.titleLabel?.font = UIFont.boldSystemFont(ofSize: 12)
        nextButton.addTarget(self, action: #selector(searchLater), for: .touchUpInside)

        sortControl.selectedSegmentIndex = query.sortOrder.rawValue
        sortControl.addTarget(self, action: #selector(sortChanged), for: .valueChanged)

        let row = UIStackView(arrangedSubviews: [prevButton, sortControl, nextButton])
        row.axis = .horizontal
        row.spacing = 6
        row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        bottomBar.addSubview(row)

        prevButton.setContentHuggingPriority(.required, for: .horizontal)
        nextButton.setContentHuggingPriority(.required, for: .horizontal)

        NSLayoutConstraint.activate([
            bottomBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bottomBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomBar.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            bottomBar.heightAnchor.constraint(equalToConstant: 48),

            topBorder.topAnchor.constraint(equalTo: bottomBar.topAnchor),
            topBorder.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor),
            topBorder.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor),
            topBorder.heightAnchor.constraint(equalToConstant: 0.5),

            row.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor, constant: 8),
            row.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor, constant: -8),
            row.centerYAnchor.constraint(equalTo: bottomBar.centerYAnchor),

            collectionView.topAnchor.constraint(equalTo: headerView.bottomAnchor),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: bottomBar.topAnchor),

            listTableView.topAnchor.constraint(equalTo: headerView.bottomAnchor),
            listTableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            listTableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            listTableView.bottomAnchor.constraint(equalTo: bottomBar.topAnchor)
        ])
    }

    private func setupLoading() {
        loadingOverlay.translatesAutoresizingMaskIntoConstraints = false
        loadingOverlay.hidesWhenStopped = true
        view.addSubview(loadingOverlay)
        NSLayoutConstraint.activate([
            loadingOverlay.centerXAnchor.constraint(equalTo: collectionView.centerXAnchor),
            loadingOverlay.centerYAnchor.constraint(equalTo: collectionView.centerYAnchor)
        ])
    }

    private func applyTheme() {
        let bg = Theme.isDark ? Theme.background : Theme.jrCardBg
        view.backgroundColor = bg
        headerView.backgroundColor = Theme.surface
        stationsLabel.textColor = Theme.isDark ? Theme.textPrimary : Theme.jrSlate
        subtitleLabel.textColor = Theme.textSecondary
        headerSep.backgroundColor = Theme.separator

        collectionView.backgroundColor = bg
        listTableView.backgroundColor = bg

        bottomBar.backgroundColor = Theme.surface
        prevButton.setTitleColor(Theme.jrPrimary, for: .normal)
        nextButton.setTitleColor(Theme.jrPrimary, for: .normal)
        sortControl.tintColor = Theme.jrPrimary
    }

    private func updateHeaderText() {
        let viaPart = query.via.isEmpty ? "" : "（経由: \(query.via)）"
        stationsLabel.text = "\(query.from)  →  \(query.to)\(viaPart)"
        let ic = query.useIC ? "IC運賃" : "きっぷ運賃"
        subtitleLabel.text = "\(headerDateFormatter.string(from: searchDate)) \(query.timeType.title)  ・  \(ic)  ・  タップで詳細"
    }

    @objc private func toggleDisplayMode() {
        isColumnMode.toggle()
        collectionView.isHidden = !isColumnMode
        listTableView.isHidden = isColumnMode
        navigationItem.rightBarButtonItem?.title = isColumnMode ? "リスト表示" : "縦カラム"
    }

    @objc private func searchEarlier() {
        searchDate = searchDate.addingTimeInterval(-15 * 60)
        reloadRoutes()
    }

    @objc private func searchLater() {
        searchDate = searchDate.addingTimeInterval(15 * 60)
        reloadRoutes()
    }

    @objc private func sortChanged() {
        let newSort = RouteSortOrder(rawValue: sortControl.selectedSegmentIndex) ?? .fastest
        query = RouteSearchQuery(from: query.from, to: query.to, via: query.via, timeType: query.timeType, sortOrder: newSort, useIC: query.useIC)
        reloadRoutes()
    }

    private func reloadRoutes() {
        updateHeaderText()
        loadingOverlay.startAnimating()
        RouteSearchService.shared.searchRoutes(query: query, date: searchDate) { [weak self] result in
            guard let self = self else { return }
            self.loadingOverlay.stopAnimating()
            switch result {
            case .success(let newRoutes):
                self.routes = newRoutes
                self.collectionView.reloadData()
                self.listTableView.reloadData()
            case .failure(let err):
                let ac = UIAlertController(title: "再検索エラー", message: err.localizedDescription, preferredStyle: .alert)
                ac.addAction(UIAlertAction(title: "OK", style: .default))
                self.present(ac, animated: true)
            }
        }
    }

    // MARK: - UICollectionView (SkewScroll Column View)
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return routes.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: SkewRouteColumnCell.reuseId, for: indexPath) as! SkewRouteColumnCell
        cell.configure(with: routes[indexPath.item])
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        let h = max(320, collectionView.bounds.height - 20)
        let w: CGFloat = min(102, max(88, (collectionView.bounds.width - 28) / 3.2))
        return CGSize(width: w, height: h)
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        openDetail(for: routes[indexPath.item])
    }

    // MARK: - UITableView (List Mode)
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return routes.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: RouteSummaryCell.reuseId, for: indexPath) as! RouteSummaryCell
        cell.configure(with: routes[indexPath.row], useIC: query.useIC)
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        openDetail(for: routes[indexPath.row])
    }

    private func openDetail(for route: RouteResult) {
        let vc = RouteDetailViewController(query: query, route: route)
        navigationController?.pushViewController(vc, animated: true)
    }
}

// MARK: - Authentic Android JR East Vertical Route Column Cell (route_list_item.xml)
final class SkewRouteColumnCell: UICollectionViewCell {
    static let reuseId = "SkewRouteColumnCell"

    private let durationLabel = UILabel()
    private let departureLabel = UILabel()
    private let pillContainer = UIView()
    private let segmentsStack = UIStackView()
    private let transferCircle = UIView()
    private let transferTitleLbl = UILabel()
    private let transferCountLbl = UILabel()
    private let arrivalLabel = UILabel()
    private let fareLabel = UILabel()
    private let badgeStack = UIStackView()
    private let firstLineLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)

        durationLabel.font = UIFont.systemFont(ofSize: 12, weight: .medium)
        durationLabel.textAlignment = .center
        durationLabel.translatesAutoresizingMaskIntoConstraints = false

        departureLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 16, weight: .bold)
        departureLabel.textAlignment = .center
        departureLabel.translatesAutoresizingMaskIntoConstraints = false

        pillContainer.layer.cornerRadius = 31
        pillContainer.layer.borderWidth = 2
        pillContainer.clipsToBounds = true
        pillContainer.translatesAutoresizingMaskIntoConstraints = false

        segmentsStack.axis = .vertical
        segmentsStack.spacing = 2
        segmentsStack.distribution = .fillEqually
        segmentsStack.translatesAutoresizingMaskIntoConstraints = false
        pillContainer.addSubview(segmentsStack)

        transferCircle.layer.cornerRadius = 24
        transferCircle.layer.shadowColor = UIColor.black.cgColor
        transferCircle.layer.shadowOpacity = 0.14
        transferCircle.layer.shadowOffset = CGSize(width: 0, height: 1)
        transferCircle.layer.shadowRadius = 2
        transferCircle.translatesAutoresizingMaskIntoConstraints = false
        pillContainer.addSubview(transferCircle)

        transferTitleLbl.text = "乗換"
        transferTitleLbl.font = UIFont.systemFont(ofSize: 10, weight: .medium)
        transferTitleLbl.textAlignment = .center
        transferTitleLbl.translatesAutoresizingMaskIntoConstraints = false

        transferCountLbl.font = UIFont.boldSystemFont(ofSize: 13)
        transferCountLbl.textAlignment = .center
        transferCountLbl.translatesAutoresizingMaskIntoConstraints = false

        transferCircle.addSubview(transferTitleLbl)
        transferCircle.addSubview(transferCountLbl)

        arrivalLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 16, weight: .bold)
        arrivalLabel.textAlignment = .center
        arrivalLabel.translatesAutoresizingMaskIntoConstraints = false

        fareLabel.font = UIFont.systemFont(ofSize: 13, weight: .semibold)
        fareLabel.textAlignment = .center
        fareLabel.translatesAutoresizingMaskIntoConstraints = false

        firstLineLabel.font = UIFont.systemFont(ofSize: 10)
        firstLineLabel.textAlignment = .center
        firstLineLabel.numberOfLines = 2
        firstLineLabel.translatesAutoresizingMaskIntoConstraints = false

        badgeStack.axis = .horizontal
        badgeStack.spacing = 4
        badgeStack.alignment = .center
        badgeStack.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(durationLabel)
        contentView.addSubview(departureLabel)
        contentView.addSubview(pillContainer)
        contentView.addSubview(arrivalLabel)
        contentView.addSubview(fareLabel)
        contentView.addSubview(badgeStack)
        contentView.addSubview(firstLineLabel)

        NSLayoutConstraint.activate([
            durationLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 4),
            durationLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 2),
            durationLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -2),

            departureLabel.topAnchor.constraint(equalTo: durationLabel.bottomAnchor, constant: 2),
            departureLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 2),
            departureLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -2),

            pillContainer.topAnchor.constraint(equalTo: departureLabel.bottomAnchor, constant: 8),
            pillContainer.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            pillContainer.widthAnchor.constraint(equalToConstant: 62),
            pillContainer.bottomAnchor.constraint(equalTo: arrivalLabel.topAnchor, constant: -8),

            segmentsStack.topAnchor.constraint(equalTo: pillContainer.topAnchor, constant: 6),
            segmentsStack.leadingAnchor.constraint(equalTo: pillContainer.leadingAnchor, constant: 6),
            segmentsStack.trailingAnchor.constraint(equalTo: pillContainer.trailingAnchor, constant: -6),
            segmentsStack.bottomAnchor.constraint(equalTo: transferCircle.topAnchor, constant: -6),

            transferCircle.centerXAnchor.constraint(equalTo: pillContainer.centerXAnchor),
            transferCircle.bottomAnchor.constraint(equalTo: pillContainer.bottomAnchor, constant: -7),
            transferCircle.widthAnchor.constraint(equalToConstant: 48),
            transferCircle.heightAnchor.constraint(equalToConstant: 48),

            transferTitleLbl.topAnchor.constraint(equalTo: transferCircle.topAnchor, constant: 8),
            transferTitleLbl.centerXAnchor.constraint(equalTo: transferCircle.centerXAnchor),

            transferCountLbl.bottomAnchor.constraint(equalTo: transferCircle.bottomAnchor, constant: -7),
            transferCountLbl.centerXAnchor.constraint(equalTo: transferCircle.centerXAnchor),

            arrivalLabel.bottomAnchor.constraint(equalTo: fareLabel.topAnchor, constant: -4),
            arrivalLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 2),
            arrivalLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -2),

            fareLabel.bottomAnchor.constraint(equalTo: badgeStack.topAnchor, constant: -5),
            fareLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 2),
            fareLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -2),

            badgeStack.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            badgeStack.bottomAnchor.constraint(equalTo: firstLineLabel.topAnchor, constant: -4),
            badgeStack.heightAnchor.constraint(equalToConstant: 22),

            firstLineLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 2),
            firstLineLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -2),
            firstLineLabel.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -2),
            firstLineLabel.heightAnchor.constraint(equalToConstant: 26)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(with route: RouteResult) {
        let slate = Theme.isDark ? Theme.textPrimary : Theme.jrSlate
        durationLabel.text = route.totalTime
        durationLabel.textColor = Theme.textSecondary

        departureLabel.text = route.departureTime
        departureLabel.textColor = slate

        arrivalLabel.text = route.arrivalTime
        arrivalLabel.textColor = slate

        fareLabel.text = route.totalPrice
        fareLabel.textColor = Theme.textSecondary

        pillContainer.backgroundColor = Theme.surface
        pillContainer.layer.borderColor = route.index == 1 ? Theme.jrPrimary.cgColor : Theme.separator.cgColor

        transferCircle.backgroundColor = Theme.isDark ? Theme.surfaceSecondary : UIColor.white
        transferTitleLbl.textColor = Theme.textSecondary
        transferCountLbl.text = "\(route.transferCount)回"
        transferCountLbl.textColor = slate

        // Render stacked colored line segments inside the capsule
        segmentsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let legsToDraw = route.legs.isEmpty ? [] : route.legs
        for leg in legsToDraw {
            let bar = UIView()
            bar.layer.cornerRadius = 6
            let lineColor: UIColor
            if leg.isWalk {
                lineColor = UIColor(hex: 0x9AA9B2)
            } else if let hex = leg.lineColorHex, let c = UIColor(hexString: hex) {
                lineColor = c
            } else {
                lineColor = Theme.lineColor(forCode: "", name: leg.lineName)
            }
            bar.backgroundColor = lineColor

            // Small white line-name initial inside bar
            let lbl = UILabel()
            lbl.text = shortLineLabel(leg.lineName)
            lbl.font = UIFont.boldSystemFont(ofSize: 9)
            lbl.textColor = .white
            lbl.textAlignment = .center
            lbl.numberOfLines = 2
            lbl.translatesAutoresizingMaskIntoConstraints = false
            bar.addSubview(lbl)
            NSLayoutConstraint.activate([
                lbl.leadingAnchor.constraint(equalTo: bar.leadingAnchor, constant: 2),
                lbl.trailingAnchor.constraint(equalTo: bar.trailingAnchor, constant: -2),
                lbl.centerYAnchor.constraint(equalTo: bar.centerYAnchor)
            ])
            segmentsStack.addArrangedSubview(bar)
        }

        // Circular Fast / Easy / Cheap badges (exact Android colors)
        badgeStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        if route.isFast { badgeStack.addArrangedSubview(makeCircleBadge(text: "早", color: Theme.badgeFast)) }
        if route.isEasy { badgeStack.addArrangedSubview(makeCircleBadge(text: "楽", color: Theme.badgeEasy)) }
        if route.isCheap { badgeStack.addArrangedSubview(makeCircleBadge(text: "安", color: Theme.badgeCheap)) }

        let lineNames = route.legs.filter { !$0.isWalk }.map { shortLineLabel($0.lineName) }
        firstLineLabel.text = lineNames.joined(separator: "→")
        firstLineLabel.textColor = Theme.textSecondary
    }

    private func shortLineLabel(_ name: String) -> String {
        var s = name.replacingOccurrences(of: "ＪＲ", with: "")
        s = s.replacingOccurrences(of: "JR", with: "")
        if s.count > 7 {
            return String(s.prefix(7))
        }
        return s
    }

    private func makeCircleBadge(text: String, color: UIColor) -> UILabel {
        let lbl = UILabel()
        lbl.text = text
        lbl.font = UIFont.boldSystemFont(ofSize: 11)
        lbl.textColor = .white
        lbl.backgroundColor = color
        lbl.textAlignment = .center
        lbl.layer.cornerRadius = 10
        lbl.clipsToBounds = true
        lbl.widthAnchor.constraint(equalToConstant: 20).isActive = true
        lbl.heightAnchor.constraint(equalToConstant: 20).isActive = true
        return lbl
    }
}

// MARK: - List Mode Route Card Cell
final class RouteSummaryCell: UITableViewCell {
    static let reuseId = "RouteSummaryCell"

    private let card = UIView()
    private let badgeRow = UIStackView()
    private let timeLabel = UILabel()
    private let metaLabel = UILabel()
    private let linesLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear
        contentView.backgroundColor = .clear

        card.layer.cornerRadius = 12
        card.layer.borderWidth = 0.5
        card.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(card)

        badgeRow.axis = .horizontal
        badgeRow.spacing = 6
        badgeRow.alignment = .center

        timeLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 18, weight: .bold)
        metaLabel.font = UIFont.systemFont(ofSize: 13, weight: .medium)
        linesLabel.font = UIFont.systemFont(ofSize: 12)
        linesLabel.numberOfLines = 2

        let stack = UIStackView(arrangedSubviews: [badgeRow, timeLabel, metaLabel, linesLabel])
        stack.axis = .vertical
        stack.spacing = 5
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)

        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 6),
            card.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),
            card.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12),
            card.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -4),

            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 10),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -10)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(with route: RouteResult, useIC: Bool) {
        card.backgroundColor = Theme.surface
        card.layer.borderColor = Theme.separator.cgColor

        badgeRow.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let idxLbl = UILabel()
        idxLbl.text = "ルート\(route.index)"
        idxLbl.font = UIFont.boldSystemFont(ofSize: 12)
        idxLbl.textColor = Theme.jrPrimary
        badgeRow.addArrangedSubview(idxLbl)

        if route.isFast { badgeRow.addArrangedSubview(makeBadge("早", Theme.badgeFast)) }
        if route.isEasy { badgeRow.addArrangedSubview(makeBadge("楽", Theme.badgeEasy)) }
        if route.isCheap { badgeRow.addArrangedSubview(makeBadge("安", Theme.badgeCheap)) }
        badgeRow.addArrangedSubview(UIView())

        timeLabel.text = "\(route.departureTime) → \(route.arrivalTime)（\(route.totalTime)）"
        timeLabel.textColor = Theme.isDark ? Theme.textPrimary : Theme.jrSlate

        let fareLabel = useIC ? "IC" : "きっぷ"
        let distText = route.distance.isEmpty ? "" : "  ・  \(route.distance)"
        metaLabel.text = "乗換 \(route.transferCount)回  ・  \(fareLabel) \(route.totalPrice)\(distText)"
        metaLabel.textColor = Theme.textPrimary

        linesLabel.text = route.legs.map { $0.lineName }.filter { !$0.isEmpty }.joined(separator: " → ")
        linesLabel.textColor = Theme.textSecondary
    }

    private func makeBadge(_ text: String, _ color: UIColor) -> UILabel {
        let lbl = UILabel()
        lbl.text = text
        lbl.font = UIFont.boldSystemFont(ofSize: 10)
        lbl.textColor = .white
        lbl.backgroundColor = color
        lbl.textAlignment = .center
        lbl.layer.cornerRadius = 9
        lbl.clipsToBounds = true
        lbl.widthAnchor.constraint(equalToConstant: 18).isActive = true
        lbl.heightAnchor.constraint(equalToConstant: 18).isActive = true
        return lbl
    }
}

// MARK: - Route Detail Screen (Android fragment_route_detail.xml + route_detail_segment_item.xml)
final class RouteDetailViewController: UIViewController {
    private let query: RouteSearchQuery
    private let route: RouteResult

    private let headerView = UIView()
    private let scrollView = UIScrollView()
    private let timelineStack = UIStackView()
    private let registerButton = UIButton(type: .system)
    private var expandedStopLegIndices = Set<Int>()

    init(query: RouteSearchQuery, route: RouteResult) {
        self.query = query
        self.route = route
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "経路詳細"
        view.backgroundColor = Theme.surface

        setupHeader()
        setupScrollTimeline()
        setupFloatingRegisterButton()
        rebuildTimeline()
        updateRegisterButtonState()
    }

    private func setupHeader() {
        headerView.backgroundColor = Theme.surface
        headerView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(headerView)

        let timeLbl = UILabel()
        timeLbl.font = UIFont.monospacedDigitSystemFont(ofSize: 19, weight: .bold)
        timeLbl.textColor = Theme.isDark ? Theme.textPrimary : Theme.jrSlate
        timeLbl.textAlignment = .center
        timeLbl.text = "\(route.departureTime)  →  \(route.arrivalTime)"
        timeLbl.translatesAutoresizingMaskIntoConstraints = false

        let subLbl = UILabel()
        subLbl.font = UIFont.systemFont(ofSize: 12, weight: .medium)
        subLbl.textColor = Theme.textSecondary
        subLbl.textAlignment = .center
        let icText = query.useIC ? "IC" : "きっぷ"
        subLbl.text = "所要時間 \(route.totalTime)  ・  乗換 \(route.transferCount)回  ・  \(icText) \(route.totalPrice)"
        subLbl.translatesAutoresizingMaskIntoConstraints = false

        let sep = UIView()
        sep.backgroundColor = Theme.separator
        sep.translatesAutoresizingMaskIntoConstraints = false

        headerView.addSubview(timeLbl)
        headerView.addSubview(subLbl)
        headerView.addSubview(sep)

        NSLayoutConstraint.activate([
            headerView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            headerView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            headerView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            timeLbl.topAnchor.constraint(equalTo: headerView.topAnchor, constant: 10),
            timeLbl.leadingAnchor.constraint(equalTo: headerView.leadingAnchor, constant: 12),
            timeLbl.trailingAnchor.constraint(equalTo: headerView.trailingAnchor, constant: -12),

            subLbl.topAnchor.constraint(equalTo: timeLbl.bottomAnchor, constant: 4),
            subLbl.leadingAnchor.constraint(equalTo: headerView.leadingAnchor, constant: 12),
            subLbl.trailingAnchor.constraint(equalTo: headerView.trailingAnchor, constant: -12),
            subLbl.bottomAnchor.constraint(equalTo: headerView.bottomAnchor, constant: -10),

            sep.leadingAnchor.constraint(equalTo: headerView.leadingAnchor),
            sep.trailingAnchor.constraint(equalTo: headerView.trailingAnchor),
            sep.bottomAnchor.constraint(equalTo: headerView.bottomAnchor),
            sep.heightAnchor.constraint(equalToConstant: 0.5)
        ])
    }

    private func setupScrollTimeline() {
        scrollView.backgroundColor = Theme.surface
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        timelineStack.axis = .vertical
        timelineStack.spacing = 0
        timelineStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(timelineStack)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: headerView.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            timelineStack.topAnchor.constraint(equalTo: scrollView.topAnchor),
            timelineStack.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            timelineStack.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            timelineStack.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: -86),
            timelineStack.widthAnchor.constraint(equalTo: scrollView.widthAnchor)
        ])
    }

    private func setupFloatingRegisterButton() {
        registerButton.titleLabel?.font = UIFont.boldSystemFont(ofSize: 16)
        registerButton.setTitleColor(.white, for: .normal)
        registerButton.backgroundColor = Theme.jrPrimary
        registerButton.layer.cornerRadius = 22
        registerButton.layer.shadowColor = UIColor.black.cgColor
        registerButton.layer.shadowOpacity = 0.2
        registerButton.layer.shadowOffset = CGSize(width: 0, height: 3)
        registerButton.layer.shadowRadius = 6
        registerButton.translatesAutoresizingMaskIntoConstraints = false
        registerButton.addTarget(self, action: #selector(toggleFavoriteRoute), for: .touchUpInside)
        view.addSubview(registerButton)

        NSLayoutConstraint.activate([
            registerButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            registerButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16),
            registerButton.widthAnchor.constraint(equalToConstant: 224),
            registerButton.heightAnchor.constraint(equalToConstant: 44)
        ])
    }

    private func updateRegisterButtonState() {
        let saved = AppStore.shared.isFavoriteRoute(from: query.from, to: query.to, via: query.via)
        if saved {
            registerButton.setTitle("★ よく見る検索に登録済", for: .normal)
            registerButton.backgroundColor = Theme.jrSlate
        } else {
            registerButton.setTitle("このルートを登録", for: .normal)
            registerButton.backgroundColor = Theme.jrPrimary
        }
    }

    @objc private func toggleFavoriteRoute() {
        let summary = route.legs.map { $0.lineName }.filter { !$0.isEmpty }.joined(separator: " → ")
        let item = FavoriteRouteItem(
            from: query.from,
            to: query.to,
            via: query.via,
            lineSummary: summary,
            useIC: query.useIC,
            sortOrder: query.sortOrder
        )
        AppStore.shared.toggleFavoriteRoute(item)
        updateRegisterButtonState()
    }

    private func rebuildTimeline() {
        timelineStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        for (idx, leg) in route.legs.enumerated() {
            // Departure / Transfer Station Banner
            let isFirst = (idx == 0)
            let prevArr = idx > 0 ? route.legs[idx - 1].arrivalTime : nil
            timelineStack.addArrangedSubview(makeStationBanner(
                stationName: leg.fromStation,
                isOrigin: isFirst,
                isDestination: false,
                transferNote: isFirst ? "出発" : (prevArr != nil ? "乗換" : nil)
            ))

            // 3-Column Segment Body (Left: Time/Platform, Center: 10pt Line Bar, Right: Line Info + Expandable Stops)
            timelineStack.addArrangedSubview(makeSegmentRow(leg: leg, index: idx))

            // Final Destination Banner after last leg
            if idx == route.legs.count - 1 {
                timelineStack.addArrangedSubview(makeStationBanner(
                    stationName: leg.toStation,
                    isOrigin: false,
                    isDestination: true,
                    transferNote: "到着"
                ))
            }
        }

        // Commuter Pass & Distance Footer Card
        if !route.commuterPasses.isEmpty || !route.distance.isEmpty {
            let footerWrap = UIView()
            footerWrap.backgroundColor = Theme.surface

            let card = UIView()
            card.backgroundColor = Theme.surfaceSecondary
            card.layer.cornerRadius = 10
            card.translatesAutoresizingMaskIntoConstraints = false
            footerWrap.addSubview(card)

            let v = UIStackView()
            v.axis = .vertical
            v.spacing = 4
            v.translatesAutoresizingMaskIntoConstraints = false
            card.addSubview(v)

            if !route.distance.isEmpty {
                let dLbl = UILabel()
                dLbl.font = UIFont.boldSystemFont(ofSize: 13)
                dLbl.textColor = Theme.textPrimary
                dLbl.text = "総距離: \(route.distance)  ・  運賃合計: \(route.totalPrice)"
                v.addArrangedSubview(dLbl)
            }
            if !route.commuterPasses.isEmpty {
                let pLbl = UILabel()
                pLbl.font = UIFont.systemFont(ofSize: 12)
                pLbl.textColor = Theme.textSecondary
                pLbl.numberOfLines = 0
                pLbl.text = "定期代目安: " + route.commuterPasses.map { "\($0.months) \($0.price)" }.joined(separator: " / ")
                v.addArrangedSubview(pLbl)
            }

            NSLayoutConstraint.activate([
                card.topAnchor.constraint(equalTo: footerWrap.topAnchor, constant: 14),
                card.leadingAnchor.constraint(equalTo: footerWrap.leadingAnchor, constant: 14),
                card.trailingAnchor.constraint(equalTo: footerWrap.trailingAnchor, constant: -14),
                card.bottomAnchor.constraint(equalTo: footerWrap.bottomAnchor, constant: -14),

                v.topAnchor.constraint(equalTo: card.topAnchor, constant: 10),
                v.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 12),
                v.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -12),
                v.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -10)
            ])
            timelineStack.addArrangedSubview(footerWrap)
        }
    }

    private func makeStationBanner(stationName: String, isOrigin: Bool, isDestination: Bool, transferNote: String?) -> UIView {
        let band = UIView()
        band.backgroundColor = Theme.isDark ? Theme.surfaceSecondary : Theme.jrCardSecondary

        let topLine = UIView()
        topLine.backgroundColor = Theme.separator
        topLine.translatesAutoresizingMaskIntoConstraints = false

        let botLine = UIView()
        botLine.backgroundColor = Theme.separator
        botLine.translatesAutoresizingMaskIntoConstraints = false

        let badgeLbl = UILabel()
        badgeLbl.font = UIFont.boldSystemFont(ofSize: 11)
        badgeLbl.textAlignment = .right
        badgeLbl.text = transferNote ?? ""
        badgeLbl.textColor = isOrigin ? Theme.jrPrimary : (isDestination ? Theme.statusSuspend : Theme.textSecondary)
        badgeLbl.translatesAutoresizingMaskIntoConstraints = false

        let node = UIView()
        node.layer.cornerRadius = 8
        node.layer.borderWidth = 3
        node.backgroundColor = Theme.surface
        node.layer.borderColor = (isOrigin ? Theme.jrPrimary : (isDestination ? Theme.jrSlate : Theme.jrPrimaryAccent)).cgColor
        node.translatesAutoresizingMaskIntoConstraints = false

        let nameLbl = UILabel()
        nameLbl.font = UIFont.boldSystemFont(ofSize: 17)
        nameLbl.textColor = Theme.isDark ? Theme.textPrimary : Theme.jrSlate
        nameLbl.text = stationName
        nameLbl.translatesAutoresizingMaskIntoConstraints = false

        band.addSubview(topLine)
        band.addSubview(botLine)
        band.addSubview(badgeLbl)
        band.addSubview(node)
        band.addSubview(nameLbl)

        NSLayoutConstraint.activate([
            band.heightAnchor.constraint(equalToConstant: 44),

            topLine.topAnchor.constraint(equalTo: band.topAnchor),
            topLine.leadingAnchor.constraint(equalTo: band.leadingAnchor),
            topLine.trailingAnchor.constraint(equalTo: band.trailingAnchor),
            topLine.heightAnchor.constraint(equalToConstant: 0.5),

            botLine.bottomAnchor.constraint(equalTo: band.bottomAnchor),
            botLine.leadingAnchor.constraint(equalTo: band.leadingAnchor),
            botLine.trailingAnchor.constraint(equalTo: band.trailingAnchor),
            botLine.heightAnchor.constraint(equalToConstant: 0.5),

            badgeLbl.leadingAnchor.constraint(equalTo: band.leadingAnchor, constant: 6),
            badgeLbl.widthAnchor.constraint(equalToConstant: 64),
            badgeLbl.centerYAnchor.constraint(equalTo: band.centerYAnchor),

            node.leadingAnchor.constraint(equalTo: badgeLbl.trailingAnchor, constant: 11),
            node.centerYAnchor.constraint(equalTo: band.centerYAnchor),
            node.widthAnchor.constraint(equalToConstant: 16),
            node.heightAnchor.constraint(equalToConstant: 16),

            nameLbl.leadingAnchor.constraint(equalTo: node.trailingAnchor, constant: 12),
            nameLbl.trailingAnchor.constraint(equalTo: band.trailingAnchor, constant: -12),
            nameLbl.centerYAnchor.constraint(equalTo: band.centerYAnchor)
        ])

        return band
    }

    private func makeSegmentRow(leg: RouteLeg, index: Int) -> UIView {
        let container = UIView()
        container.backgroundColor = Theme.surface

        let lineColor: UIColor
        if leg.isWalk {
            lineColor = UIColor(hex: 0x9AA9B2)
        } else if let hex = leg.lineColorHex, let c = UIColor(hexString: hex) {
            lineColor = c
        } else {
            lineColor = Theme.lineColor(forCode: "", name: leg.lineName)
        }

        // Left Column (Departure top, Arrival bottom)
        let depTimeLbl = UILabel()
        depTimeLbl.font = UIFont.monospacedDigitSystemFont(ofSize: 15, weight: .bold)
        depTimeLbl.textColor = Theme.isDark ? Theme.textPrimary : Theme.jrSlate
        depTimeLbl.textAlignment = .right
        depTimeLbl.text = leg.departureTime
        depTimeLbl.translatesAutoresizingMaskIntoConstraints = false

        let depPlatLbl = UILabel()
        depPlatLbl.font = UIFont.systemFont(ofSize: 11, weight: .medium)
        depPlatLbl.textColor = Theme.textSecondary
        depPlatLbl.textAlignment = .right
        depPlatLbl.text = leg.departurePlatform.isEmpty ? "" : "\(leg.departurePlatform)発"
        depPlatLbl.translatesAutoresizingMaskIntoConstraints = false

        let arrTimeLbl = UILabel()
        arrTimeLbl.font = UIFont.monospacedDigitSystemFont(ofSize: 15, weight: .bold)
        arrTimeLbl.textColor = Theme.isDark ? Theme.textPrimary : Theme.jrSlate
        arrTimeLbl.textAlignment = .right
        arrTimeLbl.text = leg.arrivalTime
        arrTimeLbl.translatesAutoresizingMaskIntoConstraints = false

        let arrPlatLbl = UILabel()
        arrPlatLbl.font = UIFont.systemFont(ofSize: 11, weight: .medium)
        arrPlatLbl.textColor = Theme.textSecondary
        arrPlatLbl.textAlignment = .right
        arrPlatLbl.text = leg.arrivalPlatform.isEmpty ? "" : "\(leg.arrivalPlatform)着"
        arrPlatLbl.translatesAutoresizingMaskIntoConstraints = false

        // Center Column: Thick 10pt vertical line bar + circular badge
        let lineBar = UIView()
        lineBar.backgroundColor = lineColor
        lineBar.layer.cornerRadius = 5
        lineBar.translatesAutoresizingMaskIntoConstraints = false

        let lineDot = UIView()
        lineDot.backgroundColor = lineColor
        lineDot.layer.cornerRadius = 11
        lineDot.layer.borderWidth = 2
        lineDot.layer.borderColor = Theme.surface.cgColor
        lineDot.translatesAutoresizingMaskIntoConstraints = false

        let dotIconLbl = UILabel()
        dotIconLbl.text = leg.isWalk ? "歩" : "電"
        dotIconLbl.font = UIFont.boldSystemFont(ofSize: 10)
        dotIconLbl.textColor = .white
        dotIconLbl.textAlignment = .center
        dotIconLbl.translatesAutoresizingMaskIntoConstraints = false
        lineDot.addSubview(dotIconLbl)

        // Right Column: Line details + expandable via stations
        let rightStack = UIStackView()
        rightStack.axis = .vertical
        rightStack.spacing = 6
        rightStack.translatesAutoresizingMaskIntoConstraints = false

        let lineNameLbl = UILabel()
        lineNameLbl.font = UIFont.boldSystemFont(ofSize: 16)
        lineNameLbl.textColor = Theme.isDark ? Theme.textPrimary : Theme.jrSlate
        lineNameLbl.numberOfLines = 0
        lineNameLbl.text = leg.lineName
        rightStack.addArrangedSubview(lineNameLbl)

        if !leg.destination.isEmpty {
            let destLbl = UILabel()
            destLbl.font = UIFont.systemFont(ofSize: 13)
            destLbl.textColor = Theme.textSecondary
            destLbl.text = leg.destination
            rightStack.addArrangedSubview(destLbl)
        }

        // Chips row (fare, exp fare, boarding position)
        var chipTexts: [String] = []
        if !leg.fareText.isEmpty { chipTexts.append("運賃 \(leg.fareText)") }
        if !leg.expFareText.isEmpty { chipTexts.append(leg.expFareText) }
        if !leg.walkNote.isEmpty { chipTexts.append("乗車位置 \(leg.walkNote)") }

        if !chipTexts.isEmpty {
            let chipLbl = UILabel()
            chipLbl.font = UIFont.systemFont(ofSize: 12, weight: .medium)
            chipLbl.textColor = Theme.jrPrimary
            chipLbl.numberOfLines = 0
            chipLbl.text = chipTexts.joined(separator: "  ・  ")
            rightStack.addArrangedSubview(chipLbl)
        }

        // Expandable Via Stations accordion (Android route_detail_via_station_section.xml)
        if !leg.stops.isEmpty {
            let isExpanded = expandedStopLegIndices.contains(index)
            let toggleBtn = UIButton(type: .system)
            let arrow = isExpanded ? "▲" : "▼"
            toggleBtn.setTitle("経由駅（\(leg.stops.count)駅）  \(arrow)", for: .normal)
            toggleBtn.titleLabel?.font = UIFont.systemFont(ofSize: 13, weight: .medium)
            toggleBtn.setTitleColor(Theme.textSecondary, for: .normal)
            toggleBtn.contentHorizontalAlignment = .left
            toggleBtn.backgroundColor = Theme.surfaceSecondary
            toggleBtn.layer.cornerRadius = 6
            toggleBtn.contentEdgeInsets = UIEdgeInsets(top: 7, left: 10, bottom: 7, right: 10)
            toggleBtn.tag = index
            toggleBtn.addTarget(self, action: #selector(toggleStopsExpanded(_:)), for: .touchUpInside)
            rightStack.addArrangedSubview(toggleBtn)

            if isExpanded {
                let stopsStack = UIStackView()
                stopsStack.axis = .vertical
                stopsStack.spacing = 4
                for st in leg.stops {
                    let rowLbl = UILabel()
                    rowLbl.font = UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .regular)
                    rowLbl.textColor = Theme.textSecondary
                    let t = st.departureTime.isEmpty ? "  --:--" : st.departureTime
                    rowLbl.text = "・ \(t)  \(st.name)"
                    stopsStack.addArrangedSubview(rowLbl)
                }
                rightStack.addArrangedSubview(stopsStack)
            }
        }

        container.addSubview(depTimeLbl)
        container.addSubview(depPlatLbl)
        container.addSubview(arrTimeLbl)
        container.addSubview(arrPlatLbl)
        container.addSubview(lineBar)
        container.addSubview(lineDot)
        container.addSubview(rightStack)

        NSLayoutConstraint.activate([
            container.heightAnchor.constraint(greaterThanOrEqualToConstant: 108),

            depTimeLbl.topAnchor.constraint(equalTo: container.topAnchor, constant: 12),
            depTimeLbl.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 4),
            depTimeLbl.widthAnchor.constraint(equalToConstant: 66),

            depPlatLbl.topAnchor.constraint(equalTo: depTimeLbl.bottomAnchor, constant: 2),
            depPlatLbl.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 4),
            depPlatLbl.widthAnchor.constraint(equalToConstant: 66),

            arrPlatLbl.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -10),
            arrPlatLbl.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 4),
            arrPlatLbl.widthAnchor.constraint(equalToConstant: 66),

            arrTimeLbl.bottomAnchor.constraint(equalTo: arrPlatLbl.topAnchor, constant: -2),
            arrTimeLbl.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 4),
            arrTimeLbl.widthAnchor.constraint(equalToConstant: 66),

            lineBar.leadingAnchor.constraint(equalTo: depTimeLbl.trailingAnchor, constant: 14),
            lineBar.topAnchor.constraint(equalTo: container.topAnchor),
            lineBar.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            lineBar.widthAnchor.constraint(equalToConstant: 10),

            lineDot.centerXAnchor.constraint(equalTo: lineBar.centerXAnchor),
            lineDot.topAnchor.constraint(equalTo: container.topAnchor, constant: 12),
            lineDot.widthAnchor.constraint(equalToConstant: 22),
            lineDot.heightAnchor.constraint(equalToConstant: 22),

            dotIconLbl.centerXAnchor.constraint(equalTo: lineDot.centerXAnchor),
            dotIconLbl.centerYAnchor.constraint(equalTo: lineDot.centerYAnchor),

            rightStack.topAnchor.constraint(equalTo: container.topAnchor, constant: 12),
            rightStack.leadingAnchor.constraint(equalTo: lineBar.trailingAnchor, constant: 14),
            rightStack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -12),
            rightStack.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -14)
        ])

        return container
    }

    @objc private func toggleStopsExpanded(_ sender: UIButton) {
        let idx = sender.tag
        if expandedStopLegIndices.contains(idx) {
            expandedStopLegIndices.remove(idx)
        } else {
            expandedStopLegIndices.insert(idx)
        }
        rebuildTimeline()
    }
}
