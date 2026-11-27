import UIKit

// MARK: - Helpers
private func parseHHMM(_ text: String) -> Int? {
    let parts = text.trimmingCharacters(in: .whitespaces).components(separatedBy: ":")
    guard parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]) else { return nil }
    return h * 60 + m
}

private func resolvedLineColor(for leg: RouteLeg) -> UIColor {
    if leg.isWalk { return UIColor(hex: 0x7A8B94) }
    if let hex = leg.lineColorHex, let c = UIColor(hexString: hex) {
        return c
    }
    return Theme.lineColor(forCode: "", name: leg.lineName)
}

private func formatPlatformBoxText(_ raw: String) -> String {
    let cleaned = raw.replacingOccurrences(of: "番線", with: "").trimmingCharacters(in: .whitespaces)
    if cleaned.isEmpty { return "" }
    return "\(cleaned) 番線"
}

private func makeNavTitleView(top: String, bottom: String) -> UIView {
    let container = UIView(frame: CGRect(x: 0, y: 0, width: 210, height: 40))
    let stack = UIStackView()
    stack.axis = .vertical
    stack.alignment = .center
    stack.spacing = 1
    stack.translatesAutoresizingMaskIntoConstraints = false

    let topLbl = UILabel()
    topLbl.text = top
    topLbl.font = UIFont.boldSystemFont(ofSize: 16)
    topLbl.textColor = .white
    topLbl.lineBreakMode = .byTruncatingMiddle

    let botLbl = UILabel()
    botLbl.text = bottom
    botLbl.font = UIFont.systemFont(ofSize: 11, weight: .medium)
    botLbl.textColor = UIColor(white: 1.0, alpha: 0.78)

    stack.addArrangedSubview(topLbl)
    stack.addArrangedSubview(botLbl)
    container.addSubview(stack)
    NSLayoutConstraint.activate([
        stack.centerXAnchor.constraint(equalTo: container.centerXAnchor),
        stack.centerYAnchor.constraint(equalTo: container.centerYAnchor),
        stack.leadingAnchor.constraint(greaterThanOrEqualTo: container.leadingAnchor),
        stack.trailingAnchor.constraint(lessThanOrEqualTo: container.trailingAnchor)
    ])
    return container
}

// MARK: - Continuous Horizontal Grid Canvas for SkewScroll
private final class TimelineGridView: UIView {
    var lineSpacing: CGFloat = 24.0
    var lineColor: UIColor = Theme.gridLine {
        didSet { setNeedsDisplay() }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        contentMode = .redraw
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        ctx.setStrokeColor(lineColor.cgColor)
        ctx.setLineWidth(0.5)
        var y: CGFloat = 12.0
        while y < bounds.height {
            ctx.move(to: CGPoint(x: 0, y: y))
            ctx.addLine(to: CGPoint(x: bounds.width, y: y))
            y += lineSpacing
        }
        ctx.strokePath()
    }
}

// MARK: - Search Results Screen (Matches Screenshot 1: Cascading SkewScroll Timeline)
final class RouteResultsViewController: UIViewController {
    private enum FilterTab: Int {
        case all = 0
        case fast = 1
        case easy = 2
        case cheap = 3
    }

    private var query: RouteSearchQuery
    private var searchDate: Date
    private var allRoutes: [RouteResult]
    private var displayedRoutes: [RouteResult] = []
    private var activeFilter: FilterTab = .all

    private let canvasScrollView = UIScrollView()
    private let gridCanvas = TimelineGridView()
    private let prevEdgeButton = UIButton(type: .system)
    private let nextEdgeButton = UIButton(type: .system)
    private let bottomTabBar = UIView()
    private var filterButtons: [UIButton] = []
    private let filterIndicator = UIView()
    private var filterIndicatorLeading: NSLayoutConstraint!
    private let bottomTopSeparator = UIView()
    private let spinner = UIActivityIndicatorView(style: .white)

    private let headerDateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = Locale(identifier: "ja_JP")
        df.timeZone = TimeZone(identifier: "Asia/Tokyo")
        df.dateFormat = "M月d日(E) HH:mm"
        return df
    }()

    init(query: RouteSearchQuery, searchDate: Date, routes: [RouteResult]) {
        self.query = query
        self.searchDate = searchDate
        self.allRoutes = routes
        self.displayedRoutes = routes
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = false
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.backBarButtonItem = UIBarButtonItem(title: "", style: .plain, target: nil, action: nil)

        setupCanvas()
        setupEdgeButtons()
        setupBottomFilterTabs()
        setupSpinner()
        applyTheme()
        updateNavTitle()
        rebuildColumns()

        NotificationCenter.default.addObserver(self, selector: #selector(applyTheme), name: Theme.didChangeNotification, object: nil)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let tabW = view.bounds.width / 4.0
        filterIndicatorLeading.constant = CGFloat(activeFilter.rawValue) * tabW
    }

    private func setupCanvas() {
        canvasScrollView.translatesAutoresizingMaskIntoConstraints = false
        canvasScrollView.alwaysBounceHorizontal = true
        canvasScrollView.alwaysBounceVertical = true
        canvasScrollView.showsHorizontalScrollIndicator = false
        canvasScrollView.showsVerticalScrollIndicator = false
        view.addSubview(canvasScrollView)

        canvasScrollView.addSubview(gridCanvas)
    }

    private func setupEdgeButtons() {
        // Left green-outlined half-pill (<)
        prevEdgeButton.setTitle("〈", for: .normal)
        prevEdgeButton.titleLabel?.font = UIFont.boldSystemFont(ofSize: 18)
        prevEdgeButton.layer.borderWidth = 2
        prevEdgeButton.layer.cornerRadius = 18
        if #available(iOS 11.0, *) {
            prevEdgeButton.layer.maskedCorners = [.layerMaxXMinYCorner, .layerMaxXMaxYCorner]
        }
        prevEdgeButton.contentEdgeInsets = UIEdgeInsets(top: 0, left: 4, bottom: 0, right: 6)
        prevEdgeButton.translatesAutoresizingMaskIntoConstraints = false
        prevEdgeButton.addTarget(self, action: #selector(searchEarlier), for: .touchUpInside)
        view.addSubview(prevEdgeButton)

        // Right green-outlined half-pill (>)
        nextEdgeButton.setTitle("〉", for: .normal)
        nextEdgeButton.titleLabel?.font = UIFont.boldSystemFont(ofSize: 18)
        nextEdgeButton.layer.borderWidth = 2
        nextEdgeButton.layer.cornerRadius = 18
        if #available(iOS 11.0, *) {
            nextEdgeButton.layer.maskedCorners = [.layerMinXMinYCorner, .layerMinXMaxYCorner]
        }
        nextEdgeButton.contentEdgeInsets = UIEdgeInsets(top: 0, left: 6, bottom: 0, right: 4)
        nextEdgeButton.translatesAutoresizingMaskIntoConstraints = false
        nextEdgeButton.addTarget(self, action: #selector(searchLater), for: .touchUpInside)
        view.addSubview(nextEdgeButton)
    }

    private func setupBottomFilterTabs() {
        bottomTabBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(bottomTabBar)

        bottomTopSeparator.translatesAutoresizingMaskIntoConstraints = false
        bottomTabBar.addSubview(bottomTopSeparator)

        let stack = UIStackView()
        stack.axis = .horizontal
        stack.distribution = .fillEqually
        stack.translatesAutoresizingMaskIntoConstraints = false
        bottomTabBar.addSubview(stack)

        let titles = ["すべて", "早", "楽", "安"]
        for (idx, t) in titles.enumerated() {
            let btn = UIButton(type: .system)
            btn.setTitle(t, for: .normal)
            btn.titleLabel?.font = UIFont.boldSystemFont(ofSize: 14)
            btn.tag = idx
            btn.addTarget(self, action: #selector(filterTabTapped(_:)), for: .touchUpInside)
            filterButtons.append(btn)
            stack.addArrangedSubview(btn)
        }

        filterIndicator.layer.cornerRadius = 1.5
        filterIndicator.translatesAutoresizingMaskIntoConstraints = false
        bottomTabBar.addSubview(filterIndicator)

        filterIndicatorLeading = filterIndicator.leadingAnchor.constraint(equalTo: bottomTabBar.leadingAnchor)

        NSLayoutConstraint.activate([
            bottomTabBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bottomTabBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomTabBar.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            bottomTabBar.heightAnchor.constraint(equalToConstant: 44),

            bottomTopSeparator.topAnchor.constraint(equalTo: bottomTabBar.topAnchor),
            bottomTopSeparator.leadingAnchor.constraint(equalTo: bottomTabBar.leadingAnchor),
            bottomTopSeparator.trailingAnchor.constraint(equalTo: bottomTabBar.trailingAnchor),
            bottomTopSeparator.heightAnchor.constraint(equalToConstant: 0.5),

            stack.topAnchor.constraint(equalTo: bottomTabBar.topAnchor),
            stack.leadingAnchor.constraint(equalTo: bottomTabBar.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: bottomTabBar.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomTabBar.bottomAnchor, constant: -3),

            filterIndicatorLeading,
            filterIndicator.bottomAnchor.constraint(equalTo: bottomTabBar.bottomAnchor),
            filterIndicator.heightAnchor.constraint(equalToConstant: 3),
            filterIndicator.widthAnchor.constraint(equalTo: bottomTabBar.widthAnchor, multiplier: 0.25),

            canvasScrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            canvasScrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            canvasScrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            canvasScrollView.bottomAnchor.constraint(equalTo: bottomTabBar.topAnchor),

            prevEdgeButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: -2),
            prevEdgeButton.bottomAnchor.constraint(equalTo: bottomTabBar.topAnchor, constant: -14),
            prevEdgeButton.widthAnchor.constraint(equalToConstant: 36),
            prevEdgeButton.heightAnchor.constraint(equalToConstant: 36),

            nextEdgeButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: 2),
            nextEdgeButton.bottomAnchor.constraint(equalTo: bottomTabBar.topAnchor, constant: -14),
            nextEdgeButton.widthAnchor.constraint(equalToConstant: 36),
            nextEdgeButton.heightAnchor.constraint(equalToConstant: 36)
        ])
    }

    private func setupSpinner() {
        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.hidesWhenStopped = true
        view.addSubview(spinner)
        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: canvasScrollView.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: canvasScrollView.centerYAnchor)
        ])
    }

    @objc private func applyTheme() {
        let canvasBg = Theme.isDark ? UIColor.black : UIColor.white
        view.backgroundColor = canvasBg
        canvasScrollView.backgroundColor = canvasBg
        gridCanvas.backgroundColor = canvasBg
        gridCanvas.lineColor = Theme.gridLine

        bottomTabBar.backgroundColor = Theme.isDark ? UIColor.black : UIColor.white
        bottomTopSeparator.backgroundColor = Theme.separator
        filterIndicator.backgroundColor = Theme.jrPrimary

        for btn in [prevEdgeButton, nextEdgeButton] {
            btn.backgroundColor = canvasBg.withAlphaComponent(0.92)
            btn.layer.borderColor = Theme.jrPrimary.cgColor
            btn.setTitleColor(Theme.jrPrimary, for: .normal)
        }

        spinner.style = Theme.isDark ? .white : .gray
        updateFilterTabColors()
        rebuildColumns()
    }

    private func updateNavTitle() {
        let subtitle = "\(headerDateFormatter.string(from: searchDate)) \(query.timeType.title)"
        navigationItem.titleView = makeNavTitleView(top: "\(query.from) → \(query.to)", bottom: subtitle)
    }

    private func updateFilterTabColors() {
        for (idx, btn) in filterButtons.enumerated() {
            let selected = (idx == activeFilter.rawValue)
            let activeColor = Theme.isDark ? UIColor.white : Theme.jrSlate
            btn.setTitleColor(selected ? activeColor : Theme.textSecondary, for: .normal)
        }
    }

    // MARK: - Build Cascading SkewScroll Columns (Exact Screenshot 1 Geometry)
    private func rebuildColumns() {
        gridCanvas.subviews.forEach { $0.removeFromSuperview() }

        let colWidth: CGFloat = 82.0
        let colGap: CGFloat = 4.0
        let leftPad: CGFloat = 8.0

        // Compute base departure minute for proportional cascading offset
        let depMins: [Int] = displayedRoutes.map { parseHHMM($0.departureTime) ?? 0 }
        let minDep = depMins.min() ?? 0

        var maxBottomY: CGFloat = 420.0

        for (i, route) in displayedRoutes.enumerated() {
            // Proportional cascading Y offset (capped per step so every route stays visible and smooth)
            let deltaMin = max(0, (depMins[i] - minDep))
            let timeBasedY = min(CGFloat(deltaMin) * 1.4, CGFloat(i) * 58.0)
            let stepFloorY = CGFloat(i) * 44.0
            let yOffset: CGFloat = 10.0 + max(stepFloorY, timeBasedY)

            // Capsule height varies slightly by duration / transfers (108..148pt)
            let durMin = max(15, (parseHHMM(route.arrivalTime) ?? 0) - (parseHHMM(route.departureTime) ?? 0))
            let baseCapH: CGFloat = route.transferCount >= 2 ? 142.0 : 118.0
            let extraCapH: CGFloat = min(26.0, CGFloat(durMin) * 0.25)
            let capsuleH = baseCapH + extraCapH

            let colHeight = 44.0 + capsuleH + 74.0
            let x = leftPad + CGFloat(i) * (colWidth + colGap)

            let colView = SkewRouteColumnView(frame: CGRect(x: x, y: yOffset, width: colWidth, height: colHeight))
            colView.configure(with: route, capsuleHeight: capsuleH)
            colView.onTap = { [weak self] in
                guard let self = self else { return }
                let detailVC = RouteDetailViewController(query: self.query, searchDate: self.searchDate, route: route)
                self.navigationController?.pushViewController(detailVC, animated: true)
            }
            gridCanvas.addSubview(colView)

            if yOffset + colHeight + 60.0 > maxBottomY {
                maxBottomY = yOffset + colHeight + 60.0
            }
        }

        let totalW = max(view.bounds.width, leftPad * 2 + CGFloat(displayedRoutes.count) * (colWidth + colGap) + 16.0)
        let totalH = max(view.bounds.height - 140.0, maxBottomY)
        gridCanvas.frame = CGRect(x: 0, y: 0, width: totalW, height: totalH)
        canvasScrollView.contentSize = CGSize(width: totalW, height: totalH)
        gridCanvas.setNeedsDisplay()
    }

    // MARK: - Actions
    @objc private func filterTabTapped(_ sender: UIButton) {
        guard let tab = FilterTab(rawValue: sender.tag) else { return }
        activeFilter = tab
        updateFilterTabColors()
        let tabW = view.bounds.width / 4.0
        filterIndicatorLeading.constant = CGFloat(tab.rawValue) * tabW
        UIView.animate(withDuration: 0.2) { self.bottomTabBar.layoutIfNeeded() }

        switch tab {
        case .all:
            displayedRoutes = allRoutes
            rebuildColumns()
        case .fast:
            let filtered = allRoutes.filter { $0.isFast }
            if !filtered.isEmpty {
                displayedRoutes = filtered + allRoutes.filter { !$0.isFast }
                rebuildColumns()
            } else {
                reloadWithSort(.fastest)
            }
        case .easy:
            let sorted = allRoutes.sorted { $0.transferCount < $1.transferCount }
            displayedRoutes = sorted
            rebuildColumns()
        case .cheap:
            let filtered = allRoutes.filter { $0.isCheap }
            if !filtered.isEmpty {
                displayedRoutes = filtered + allRoutes.filter { !$0.isCheap }
                rebuildColumns()
            } else {
                reloadWithSort(.cheapest)
            }
        }
        canvasScrollView.setContentOffset(.zero, animated: true)
    }

    @objc private func searchEarlier() {
        searchDate = searchDate.addingTimeInterval(-15 * 60)
        reloadWithSort(query.sortOrder)
    }

    @objc private func searchLater() {
        searchDate = searchDate.addingTimeInterval(15 * 60)
        reloadWithSort(query.sortOrder)
    }

    private func reloadWithSort(_ sort: RouteSortOrder) {
        query = RouteSearchQuery(from: query.from, to: query.to, via: query.via, timeType: query.timeType, sortOrder: sort, useIC: query.useIC)
        updateNavTitle()
        spinner.startAnimating()
        RouteSearchService.shared.searchRoutes(query: query, date: searchDate) { [weak self] result in
            guard let self = self else { return }
            self.spinner.stopAnimating()
            switch result {
            case .success(let routes):
                self.allRoutes = routes
                self.displayedRoutes = routes
                self.rebuildColumns()
                self.canvasScrollView.setContentOffset(.zero, animated: true)
            case .failure(let err):
                let ac = UIAlertController(title: "検索エラー", message: err.localizedDescription, preferredStyle: .alert)
                ac.addAction(UIAlertAction(title: "OK", style: .default))
                self.present(ac, animated: true)
            }
        }
    }
}

// MARK: - Individual SkewScroll Route Column (Exact Match to Screenshot 1 Capsule)
private final class SkewRouteColumnView: UIControl {
    var onTap: (() -> Void)?

    private let durationLabel = UILabel()
    private let departureLabel = UILabel()
    private let capsuleView = UIView()
    private let arrivalLabel = UILabel()
    private let fareLabel = UILabel()
    private let badgesStack = UIStackView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        addTarget(self, action: #selector(tapped), for: .touchUpInside)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    @objc private func tapped() {
        UIView.animate(withDuration: 0.08, animations: { self.alpha = 0.65 }) { _ in
            UIView.animate(withDuration: 0.12) { self.alpha = 1.0 }
            self.onTap?()
        }
    }

    func configure(with route: RouteResult, capsuleHeight: CGFloat) {
        subviews.forEach { $0.removeFromSuperview() }
        let primaryText = Theme.isDark ? UIColor.white : Theme.jrSlate
        let mutedText = Theme.isDark ? UIColor(hex: 0x99ABB5) : Theme.jrPrimaryAccent

        // 1. Duration & Departure Time above capsule
        durationLabel.text = route.totalTime
        durationLabel.font = UIFont.boldSystemFont(ofSize: 13)
        durationLabel.textColor = mutedText
        durationLabel.textAlignment = .center
        durationLabel.frame = CGRect(x: 0, y: 0, width: bounds.width, height: 17)
        addSubview(durationLabel)

        departureLabel.text = route.departureTime
        departureLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 15, weight: .bold)
        departureLabel.textColor = primaryText
        departureLabel.textAlignment = .center
        departureLabel.frame = CGRect(x: 0, y: 18, width: bounds.width, height: 20)
        addSubview(departureLabel)

        // 2. Dark Charcoal Stadium Pill Capsule (66pt wide, cornerRadius 33pt)
        let capW: CGFloat = 66.0
        let capX: CGFloat = (bounds.width - capW) / 2.0
        let capY: CGFloat = 44.0
        capsuleView.frame = CGRect(x: capX, y: capY, width: capW, height: capsuleHeight)
        capsuleView.backgroundColor = Theme.capsuleBackground
        capsuleView.layer.cornerRadius = capW / 2.0
        capsuleView.clipsToBounds = true
        capsuleView.isUserInteractionEnabled = false
        capsuleView.subviews.forEach { $0.removeFromSuperview() }
        addSubview(capsuleView)

        let railLegs = route.legs.filter { !$0.isWalk }
        let firstLeg = railLegs.first ?? route.legs.first

        // Top square line badge inside capsule (34x34pt)
        if let leg0 = firstLeg {
            let sq = UILabel(frame: CGRect(x: (capW - 34) / 2, y: 20, width: 34, height: 34))
            sq.backgroundColor = resolvedLineColor(for: leg0)
            sq.text = Theme.lineSymbol(for: leg0.lineName)
            sq.font = UIFont.boldSystemFont(ofSize: 15)
            sq.textColor = .white
            sq.textAlignment = .center
            sq.layer.cornerRadius = 3
            sq.clipsToBounds = true
            capsuleView.addSubview(sq)
        }

        // First transfer station name inside capsule (e.g. 沼津)
        if railLegs.count >= 2 {
            let transferStation = cleanShortStation(railLegs[0].toStation)
            let stLbl = UILabel(frame: CGRect(x: 4, y: 60, width: capW - 8, height: 18))
            stLbl.text = transferStation
            stLbl.font = UIFont.boldSystemFont(ofSize: 12)
            stLbl.textColor = primaryText
            stLbl.textAlignment = .center
            stLbl.adjustsFontSizeToFitWidth = true
            stLbl.minimumScaleFactor = 0.7
            capsuleView.addSubview(stLbl)

            if route.transferCount >= 2 {
                // Circular "乗換 X回" badge at bottom of capsule (Screenshot 1 Col 2 & 4)
                let circD: CGFloat = 48.0
                let circ = UIView(frame: CGRect(x: (capW - circD) / 2, y: capsuleHeight - circD - 10, width: circD, height: circD))
                circ.backgroundColor = Theme.isDark ? UIColor.black : UIColor.white
                circ.layer.cornerRadius = circD / 2.0

                let t1 = UILabel(frame: CGRect(x: 0, y: 8, width: circD, height: 14))
                t1.text = "乗換"
                t1.font = UIFont.systemFont(ofSize: 11, weight: .medium)
                t1.textColor = Theme.isDark ? UIColor(hex: 0xC8D4DA) : Theme.jrPrimaryAccent
                t1.textAlignment = .center

                let t2 = UILabel(frame: CGRect(x: 0, y: 23, width: circD, height: 17))
                t2.text = "\(route.transferCount)回"
                t2.font = UIFont.boldSystemFont(ofSize: 13)
                t2.textColor = primaryText
                t2.textAlignment = .center

                circ.addSubview(t1)
                circ.addSubview(t2)
                capsuleView.addSubview(circ)
            } else {
                // Single transfer: horizontal color strip of 2nd line (Screenshot 1 Col 1 & 3)
                let bar = UIView(frame: CGRect(x: (capW - 34) / 2, y: 84, width: 34, height: 6))
                bar.backgroundColor = resolvedLineColor(for: railLegs[1])
                bar.layer.cornerRadius = 1.5
                capsuleView.addSubview(bar)
            }
        } else if let leg0 = firstLeg {
            // Direct train (0 transfers): show vertical color strip + "直通"
            let directLbl = UILabel(frame: CGRect(x: 4, y: 62, width: capW - 8, height: 16))
            directLbl.text = "乗換なし"
            directLbl.font = UIFont.boldSystemFont(ofSize: 10)
            directLbl.textColor = mutedText
            directLbl.textAlignment = .center
            capsuleView.addSubview(directLbl)

            let bar = UIView(frame: CGRect(x: (capW - 34) / 2, y: 84, width: 34, height: 6))
            bar.backgroundColor = resolvedLineColor(for: leg0)
            bar.layer.cornerRadius = 1.5
            capsuleView.addSubview(bar)
        }

        // 3. Arrival Time, Fare, and Circular Badges below capsule
        let footerY = capY + capsuleHeight + 6.0

        arrivalLabel.text = route.arrivalTime
        arrivalLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 15, weight: .bold)
        arrivalLabel.textColor = primaryText
        arrivalLabel.textAlignment = .center
        arrivalLabel.frame = CGRect(x: 0, y: footerY, width: bounds.width, height: 19)
        addSubview(arrivalLabel)

        fareLabel.text = route.totalPrice
        fareLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 14, weight: .bold)
        fareLabel.textColor = mutedText
        fareLabel.textAlignment = .center
        fareLabel.frame = CGRect(x: 0, y: footerY + 20, width: bounds.width, height: 18)
        addSubview(fareLabel)

        badgesStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        badgesStack.axis = .horizontal
        badgesStack.spacing = 4
        badgesStack.alignment = .center
        badgesStack.isUserInteractionEnabled = false

        var count = 0
        if route.isFast { badgesStack.addArrangedSubview(makeBadge("早", Theme.badgeFast)); count += 1 }
        if route.isEasy { badgesStack.addArrangedSubview(makeBadge("楽", Theme.badgeEasy)); count += 1 }
        if route.isCheap { badgesStack.addArrangedSubview(makeBadge("安", Theme.badgeCheap)); count += 1 }

        if count > 0 {
            let stackW = CGFloat(count) * 20.0 + CGFloat(max(0, count - 1)) * 4.0
            badgesStack.frame = CGRect(x: (bounds.width - stackW) / 2.0, y: footerY + 42, width: stackW, height: 20)
            addSubview(badgesStack)
        }
    }

    private func cleanShortStation(_ name: String) -> String {
        if let idx = name.firstIndex(of: "(") {
            return String(name[..<idx])
        }
        return name
    }

    private func makeBadge(_ text: String, _ color: UIColor) -> UILabel {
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

// MARK: - Route Detail Screen (Exact Match to Screenshot 2: 3-Column Timeline)
final class RouteDetailViewController: UIViewController {
    private var query: RouteSearchQuery
    private var searchDate: Date
    private var route: RouteResult

    private let scrollView = UIScrollView()
    private let timelineStack = UIStackView()
    private var expandedStopLegIndices = Set<Int>()
    private let spinner = UIActivityIndicatorView(style: .white)

    private let navDateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = Locale(identifier: "ja_JP")
        df.timeZone = TimeZone(identifier: "Asia/Tokyo")
        df.dateFormat = "M月d日(E)"
        return df
    }()

    init(query: RouteSearchQuery, searchDate: Date, route: RouteResult) {
        self.query = query
        self.searchDate = searchDate
        self.route = route
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = false
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .action, target: self, action: #selector(shareRoute))
        updateNavTitle()

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        timelineStack.axis = .vertical
        timelineStack.spacing = 0
        timelineStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(timelineStack)

        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.hidesWhenStopped = true
        view.addSubview(spinner)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            timelineStack.topAnchor.constraint(equalTo: scrollView.topAnchor),
            timelineStack.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            timelineStack.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            timelineStack.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: -24),
            timelineStack.widthAnchor.constraint(equalTo: scrollView.widthAnchor),

            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])

        applyTheme()
        NotificationCenter.default.addObserver(self, selector: #selector(applyTheme), name: Theme.didChangeNotification, object: nil)
    }

    private func updateNavTitle() {
        navigationItem.titleView = makeNavTitleView(
            top: "\(route.departureTime) → \(route.arrivalTime)",
            bottom: navDateFormatter.string(from: searchDate)
        )
    }

    @objc private func applyTheme() {
        let bg = Theme.isDark ? UIColor.black : UIColor.white
        view.backgroundColor = bg
        scrollView.backgroundColor = bg
        spinner.style = Theme.isDark ? .white : .gray
        rebuildTimeline()
    }

    private func rebuildTimeline() {
        timelineStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        for (idx, leg) in route.legs.enumerated() {
            let isFirst = (idx == 0)
            var transferMinutes: Int? = nil
            if idx > 0, let prevArr = parseHHMM(route.legs[idx - 1].arrivalTime), let curDep = parseHHMM(leg.departureTime) {
                let diff = curDep - prevArr
                if diff >= 0 && diff < 180 { transferMinutes = diff }
            }

            // Station Block (Screenshot 2: 下土狩 > / 出発時刻を変更 > / 沼津 > 🚶 2分)
            timelineStack.addArrangedSubview(makeStationBlock(
                stationName: leg.fromStation,
                transferMinutes: transferMinutes,
                showChangeTimeButton: true,
                isArrivalEnd: false
            ))
            timelineStack.addArrangedSubview(makeFullSeparator())

            // Ride Segment Row (Screenshot 2: Left times+boxes | Center Square+10pt Bar | Right Line+Dest+N駅目で降りる)
            timelineStack.addArrangedSubview(makeSegmentBlock(leg: leg, index: idx))
            timelineStack.addArrangedSubview(makeFullSeparator())

            // Final Destination Station Block
            if idx == route.legs.count - 1 {
                timelineStack.addArrangedSubview(makeStationBlock(
                    stationName: leg.toStation,
                    transferMinutes: nil,
                    showChangeTimeButton: false,
                    isArrivalEnd: true
                ))
                timelineStack.addArrangedSubview(makeFullSeparator())
            }
        }

        // Bottom Fare Summary & Register Favorite Route Pill ("このルートを登録")
        timelineStack.addArrangedSubview(makeFooterSummaryAndRegister())
    }

    // MARK: - Station Header Block (Exact Screenshot 2 Layout)
    private func makeStationBlock(stationName: String, transferMinutes: Int?, showChangeTimeButton: Bool, isArrivalEnd: Bool) -> UIView {
        let block = UIView()
        block.backgroundColor = Theme.isDark ? UIColor.black : UIColor.white
        let primaryText = Theme.isDark ? UIColor.white : Theme.jrSlate

        let contentStack = UIStackView()
        contentStack.axis = .vertical
        contentStack.alignment = .leading
        contentStack.spacing = 10
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        block.addSubview(contentStack)

        // Row 1: Station Name + Green (>) circle + Transfer walk minutes
        let topRow = UIStackView()
        topRow.axis = .horizontal
        topRow.alignment = .center
        topRow.spacing = 8

        let stBtn = UIButton(type: .system)
        stBtn.setTitle(cleanStationName(stationName), for: .normal)
        stBtn.titleLabel?.font = UIFont.boldSystemFont(ofSize: 18)
        stBtn.setTitleColor(primaryText, for: .normal)
        stBtn.accessibilityHint = cleanStationName(stationName)
        stBtn.addTarget(self, action: #selector(stationTapped(_:)), for: .touchUpInside)
        topRow.addArrangedSubview(stBtn)

        let greenChevron = UILabel()
        greenChevron.text = "›"
        greenChevron.font = UIFont.boldSystemFont(ofSize: 14)
        greenChevron.textColor = Theme.isDark ? UIColor.black : UIColor.white
        greenChevron.backgroundColor = Theme.jrPrimary
        greenChevron.textAlignment = .center
        greenChevron.layer.cornerRadius = 9
        greenChevron.clipsToBounds = true
        greenChevron.widthAnchor.constraint(equalToConstant: 18).isActive = true
        greenChevron.heightAnchor.constraint(equalToConstant: 18).isActive = true
        topRow.addArrangedSubview(greenChevron)

        if let mins = transferMinutes {
            let walkLbl = UILabel()
            walkLbl.text = "  🚶 \(mins)分"
            walkLbl.font = UIFont.boldSystemFont(ofSize: 15)
            walkLbl.textColor = primaryText
            topRow.addArrangedSubview(walkLbl)
        } else if isArrivalEnd {
            let arrTag = UILabel()
            arrTag.text = "  到着  (\(route.totalTime) / \(route.totalPrice))"
            arrTag.font = UIFont.systemFont(ofSize: 13, weight: .medium)
            arrTag.textColor = Theme.textSecondary
            topRow.addArrangedSubview(arrTag)
        }

        contentStack.addArrangedSubview(topRow)

        // Row 2: Outlined "出発時刻を変更  >" pill button
        if showChangeTimeButton {
            let changeBtn = UIButton(type: .system)
            changeBtn.setTitle("出発時刻を変更  ›", for: .normal)
            changeBtn.titleLabel?.font = UIFont.systemFont(ofSize: 13, weight: .medium)
            changeBtn.setTitleColor(Theme.isDark ? UIColor(hex: 0xD0DCE2) : Theme.jrSlate, for: .normal)
            changeBtn.layer.borderWidth = 1
            changeBtn.layer.borderColor = Theme.separator.cgColor
            changeBtn.layer.cornerRadius = 8
            changeBtn.contentEdgeInsets = UIEdgeInsets(top: 7, left: 12, bottom: 7, right: 12)
            changeBtn.addTarget(self, action: #selector(changeTimeTapped), for: .touchUpInside)
            contentStack.addArrangedSubview(changeBtn)
        }

        NSLayoutConstraint.activate([
            contentStack.topAnchor.constraint(equalTo: block.topAnchor, constant: 14),
            contentStack.leadingAnchor.constraint(equalTo: block.leadingAnchor, constant: 72),
            contentStack.trailingAnchor.constraint(equalTo: block.trailingAnchor, constant: -14),
            contentStack.bottomAnchor.constraint(equalTo: block.bottomAnchor, constant: -14)
        ])

        return block
    }

    // MARK: - 3-Column Ride Segment Block (Exact Screenshot 2 Layout)
    private func makeSegmentBlock(leg: RouteLeg, index: Int) -> UIView {
        let block = UIView()
        block.backgroundColor = Theme.isDark ? UIColor.black : UIColor.white
        let primaryText = Theme.isDark ? UIColor.white : Theme.jrSlate
        let mutedText = Theme.textSecondary
        let lineColor = resolvedLineColor(for: leg)

        // LEFT COLUMN (Departure top, Arrival bottom — right aligned in 68pt)
        let leftTopStack = UIStackView()
        leftTopStack.axis = .vertical
        leftTopStack.alignment = .trailing
        leftTopStack.spacing = 4
        leftTopStack.translatesAutoresizingMaskIntoConstraints = false

        let depLbl = UILabel()
        depLbl.text = leg.departureTime
        depLbl.font = UIFont.monospacedDigitSystemFont(ofSize: 16, weight: .bold)
        depLbl.textColor = primaryText
        leftTopStack.addArrangedSubview(depLbl)

        let depPlatText = formatPlatformBoxText(leg.departurePlatform)
        if !depPlatText.isEmpty {
            leftTopStack.addArrangedSubview(makePlatformBox(depPlatText, textColor: primaryText))
        }

        if leg.isFirstStation {
            let firstBadge = UILabel()
            firstBadge.text = " 当駅始発 "
            firstBadge.font = UIFont.boldSystemFont(ofSize: 10)
            firstBadge.textColor = .white
            firstBadge.backgroundColor = Theme.badgeFirstStation
            firstBadge.layer.cornerRadius = 4
            firstBadge.clipsToBounds = true
            firstBadge.heightAnchor.constraint(equalToConstant: 18).isActive = true
            leftTopStack.addArrangedSubview(firstBadge)
        }

        let leftBotStack = UIStackView()
        leftBotStack.axis = .vertical
        leftBotStack.alignment = .trailing
        leftBotStack.spacing = 4
        leftBotStack.translatesAutoresizingMaskIntoConstraints = false

        let arrPlatText = formatPlatformBoxText(leg.arrivalPlatform)
        if !arrPlatText.isEmpty {
            leftBotStack.addArrangedSubview(makePlatformBox(arrPlatText, textColor: primaryText))
        }

        let arrLbl = UILabel()
        arrLbl.text = leg.arrivalTime
        arrLbl.font = UIFont.monospacedDigitSystemFont(ofSize: 16, weight: .bold)
        arrLbl.textColor = primaryText
        leftBotStack.addArrangedSubview(arrLbl)

        // CENTER COLUMN: 32x32 Square Line Code Badge + 10pt Vertical Rounded Bar
        let squareBadge = UILabel()
        squareBadge.text = leg.isWalk ? "歩" : Theme.lineSymbol(for: leg.lineName)
        squareBadge.font = UIFont.boldSystemFont(ofSize: 15)
        squareBadge.textColor = .white
        squareBadge.textAlignment = .center
        squareBadge.backgroundColor = lineColor
        squareBadge.layer.cornerRadius = 3
        squareBadge.clipsToBounds = true
        squareBadge.translatesAutoresizingMaskIntoConstraints = false

        let verticalBar = UIView()
        verticalBar.backgroundColor = lineColor
        verticalBar.layer.cornerRadius = 5
        verticalBar.translatesAutoresizingMaskIntoConstraints = false

        // RIGHT COLUMN: Line Name, Destination, Fare/Boarding, "N駅目 で降りる ∨"
        let rightTopStack = UIStackView()
        rightTopStack.axis = .vertical
        rightTopStack.spacing = 3
        rightTopStack.translatesAutoresizingMaskIntoConstraints = false

        let lineNameLbl = UILabel()
        lineNameLbl.text = leg.lineName
        lineNameLbl.font = UIFont.boldSystemFont(ofSize: 18)
        lineNameLbl.textColor = primaryText
        lineNameLbl.numberOfLines = 0
        rightTopStack.addArrangedSubview(lineNameLbl)

        if !leg.destination.isEmpty {
            let destLbl = UILabel()
            destLbl.text = leg.destination
            destLbl.font = UIFont.systemFont(ofSize: 14, weight: .medium)
            destLbl.textColor = mutedText
            rightTopStack.addArrangedSubview(destLbl)
        }

        var extraMeta: [String] = []
        if !leg.fareText.isEmpty { extraMeta.append(leg.fareText) }
        if !leg.expFareText.isEmpty { extraMeta.append(leg.expFareText) }
        if !leg.walkNote.isEmpty { extraMeta.append(leg.walkNote) }
        if !extraMeta.isEmpty {
            let metaLbl = UILabel()
            metaLbl.text = extraMeta.joined(separator: "  ・  ")
            metaLbl.font = UIFont.systemFont(ofSize: 12)
            metaLbl.textColor = Theme.jrPrimary
            metaLbl.numberOfLines = 0
            rightTopStack.addArrangedSubview(metaLbl)
        }

        // Bottom right: "N駅目 で降りる   ∨" + expandable stops
        let stopsContainer = UIStackView()
        stopsContainer.axis = .vertical
        stopsContainer.spacing = 6
        stopsContainer.translatesAutoresizingMaskIntoConstraints = false

        let stopCount = leg.stops.count + 1
        let isExpanded = expandedStopLegIndices.contains(index)

        let dropOffBtn = UIButton(type: .system)
        dropOffBtn.contentHorizontalAlignment = .left
        let attr = NSMutableAttributedString(string: "\(stopCount)駅目", attributes: [
            .font: UIFont.boldSystemFont(ofSize: 14),
            .foregroundColor: primaryText
        ])
        attr.append(NSAttributedString(string: " で降りる", attributes: [
            .font: UIFont.systemFont(ofSize: 13),
            .foregroundColor: mutedText
        ]))
        dropOffBtn.setAttributedTitle(attr, for: .normal)
        dropOffBtn.tag = index
        dropOffBtn.addTarget(self, action: #selector(toggleStops(_:)), for: .touchUpInside)

        let chevronLbl = UILabel()
        chevronLbl.text = isExpanded ? "∧" : "∨"
        chevronLbl.font = UIFont.boldSystemFont(ofSize: 14)
        chevronLbl.textColor = mutedText
        chevronLbl.setContentHuggingPriority(.required, for: .horizontal)

        let dropOffRow = UIStackView(arrangedSubviews: [dropOffBtn, chevronLbl])
        dropOffRow.axis = .horizontal
        dropOffRow.alignment = .center
        stopsContainer.addArrangedSubview(dropOffRow)

        if isExpanded && !leg.stops.isEmpty {
            let listStack = UIStackView()
            listStack.axis = .vertical
            listStack.spacing = 4
            for st in leg.stops {
                let stLbl = UILabel()
                let t = st.departureTime.isEmpty ? "--:--" : st.departureTime
                stLbl.text = "\(t)  \(st.name)"
                stLbl.font = UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .regular)
                stLbl.textColor = mutedText
                listStack.addArrangedSubview(stLbl)
            }
            stopsContainer.addArrangedSubview(listStack)
        }

        block.addSubview(leftTopStack)
        block.addSubview(leftBotStack)
        block.addSubview(verticalBar)
        block.addSubview(squareBadge)
        block.addSubview(rightTopStack)
        block.addSubview(stopsContainer)

        NSLayoutConstraint.activate([
            block.heightAnchor.constraint(greaterThanOrEqualToConstant: 122),

            leftTopStack.topAnchor.constraint(equalTo: block.topAnchor, constant: 16),
            leftTopStack.leadingAnchor.constraint(equalTo: block.leadingAnchor, constant: 4),
            leftTopStack.widthAnchor.constraint(equalToConstant: 64),

            leftBotStack.bottomAnchor.constraint(equalTo: block.bottomAnchor, constant: -14),
            leftBotStack.leadingAnchor.constraint(equalTo: block.leadingAnchor, constant: 4),
            leftBotStack.widthAnchor.constraint(equalToConstant: 64),
            leftBotStack.topAnchor.constraint(greaterThanOrEqualTo: leftTopStack.bottomAnchor, constant: 14),

            squareBadge.leadingAnchor.constraint(equalTo: leftTopStack.trailingAnchor, constant: 8),
            squareBadge.topAnchor.constraint(equalTo: block.topAnchor, constant: 14),
            squareBadge.widthAnchor.constraint(equalToConstant: 32),
            squareBadge.heightAnchor.constraint(equalToConstant: 32),

            verticalBar.centerXAnchor.constraint(equalTo: squareBadge.centerXAnchor),
            verticalBar.topAnchor.constraint(equalTo: squareBadge.bottomAnchor, constant: -2),
            verticalBar.bottomAnchor.constraint(equalTo: block.bottomAnchor, constant: -14),
            verticalBar.widthAnchor.constraint(equalToConstant: 10),

            rightTopStack.topAnchor.constraint(equalTo: block.topAnchor, constant: 14),
            rightTopStack.leadingAnchor.constraint(equalTo: squareBadge.trailingAnchor, constant: 12),
            rightTopStack.trailingAnchor.constraint(equalTo: block.trailingAnchor, constant: -14),

            stopsContainer.topAnchor.constraint(greaterThanOrEqualTo: rightTopStack.bottomAnchor, constant: 18),
            stopsContainer.leadingAnchor.constraint(equalTo: rightTopStack.leadingAnchor),
            stopsContainer.trailingAnchor.constraint(equalTo: block.trailingAnchor, constant: -14),
            stopsContainer.bottomAnchor.constraint(equalTo: block.bottomAnchor, constant: -14)
        ])

        return block
    }

    private func makePlatformBox(_ text: String, textColor: UIColor) -> UILabel {
        let lbl = UILabel()
        lbl.text = " \(text) "
        lbl.font = UIFont.boldSystemFont(ofSize: 11)
        lbl.textColor = textColor
        lbl.layer.borderWidth = 1
        lbl.layer.borderColor = textColor.withAlphaComponent(0.75).cgColor
        lbl.layer.cornerRadius = 4
        lbl.heightAnchor.constraint(equalToConstant: 20).isActive = true
        return lbl
    }

    private func makeFullSeparator() -> UIView {
        let sep = UIView()
        sep.backgroundColor = Theme.separator
        sep.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
        return sep
    }

    private func makeFooterSummaryAndRegister() -> UIView {
        let wrap = UIView()
        wrap.backgroundColor = Theme.isDark ? UIColor.black : UIColor.white

        let v = UIStackView()
        v.axis = .vertical
        v.alignment = .center
        v.spacing = 12
        v.translatesAutoresizingMaskIntoConstraints = false
        wrap.addSubview(v)

        var infoParts: [String] = ["運賃 \(route.totalPrice)", "所要時間 \(route.totalTime)", "乗換 \(route.transferCount)回"]
        if !route.distance.isEmpty { infoParts.append(route.distance) }
        let metaLbl = UILabel()
        metaLbl.text = infoParts.joined(separator: "  ・  ")
        metaLbl.font = UIFont.systemFont(ofSize: 12, weight: .medium)
        metaLbl.textColor = Theme.textSecondary
        metaLbl.textAlignment = .center
        metaLbl.numberOfLines = 0
        v.addArrangedSubview(metaLbl)

        if !route.commuterPasses.isEmpty {
            let passLbl = UILabel()
            passLbl.text = "定期代目安: " + route.commuterPasses.map { "\($0.months) \($0.price)" }.joined(separator: " / ")
            passLbl.font = UIFont.systemFont(ofSize: 11)
            passLbl.textColor = Theme.textSecondary
            passLbl.textAlignment = .center
            passLbl.numberOfLines = 0
            v.addArrangedSubview(passLbl)
        }

        let regBtn = UIButton(type: .system)
        let saved = AppStore.shared.isFavoriteRoute(from: query.from, to: query.to, via: query.via)
        regBtn.setTitle(saved ? "★ よく見る検索に登録済" : "このルートを登録", for: .normal)
        regBtn.titleLabel?.font = UIFont.boldSystemFont(ofSize: 16)
        regBtn.setTitleColor(.white, for: .normal)
        regBtn.backgroundColor = saved ? Theme.jrSlate : Theme.jrPrimary
        regBtn.layer.cornerRadius = 22
        regBtn.widthAnchor.constraint(equalToConstant: 224).isActive = true
        regBtn.heightAnchor.constraint(equalToConstant: 44).isActive = true
        regBtn.addTarget(self, action: #selector(toggleFavoriteRoute), for: .touchUpInside)
        v.addArrangedSubview(regBtn)

        NSLayoutConstraint.activate([
            v.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 18),
            v.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 16),
            v.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -16),
            v.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -18)
        ])
        return wrap
    }

    private func cleanStationName(_ name: String) -> String {
        if let idx = name.firstIndex(of: "(") {
            return String(name[..<idx])
        }
        return name
    }

    // MARK: - Actions
    @objc private func toggleStops(_ sender: UIButton) {
        let idx = sender.tag
        if expandedStopLegIndices.contains(idx) {
            expandedStopLegIndices.remove(idx)
        } else {
            expandedStopLegIndices.insert(idx)
        }
        rebuildTimeline()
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
        rebuildTimeline()
    }

    @objc private func stationTapped(_ sender: UIButton) {
        guard let name = sender.accessibilityHint, !name.isEmpty else { return }
        spinner.startAnimating()
        TimetableService.shared.searchStations(query: name) { [weak self] result in
            guard let self = self else { return }
            self.spinner.stopAnimating()
            if case .success(let stations) = result, let first = stations.first {
                self.navigationController?.pushViewController(StationDetailViewController(station: first), animated: true)
            } else {
                let ac = UIAlertController(title: "\(name)駅", message: "JR東日本の時刻表ページが見つかりませんでした。", preferredStyle: .alert)
                ac.addAction(UIAlertAction(title: "OK", style: .default))
                self.present(ac, animated: true)
            }
        }
    }

    @objc private func changeTimeTapped() {
        let sheet = UIAlertController(title: "出発時刻を変更", message: nil, preferredStyle: .actionSheet)
        let shifts: [(String, TimeInterval)] = [
            ("30分前", -30 * 60),
            ("15分前", -15 * 60),
            ("15分後", 15 * 60),
            ("30分後", 30 * 60),
            ("現在時刻", 0)
        ]
        for (label, delta) in shifts {
            sheet.addAction(UIAlertAction(title: label, style: .default) { [weak self] _ in
                guard let self = self else { return }
                let nextDate = (delta == 0) ? Date() : self.searchDate.addingTimeInterval(delta)
                self.refetchRoute(at: nextDate)
            })
        }
        sheet.addAction(UIAlertAction(title: "キャンセル", style: .cancel))
        present(sheet, animated: true)
    }

    private func refetchRoute(at newDate: Date) {
        spinner.startAnimating()
        RouteSearchService.shared.searchRoutes(query: query, date: newDate) { [weak self] result in
            guard let self = self else { return }
            self.spinner.stopAnimating()
            switch result {
            case .success(let routes):
                if let first = routes.first {
                    self.searchDate = newDate
                    self.route = first
                    self.expandedStopLegIndices.removeAll()
                    self.updateNavTitle()
                    self.rebuildTimeline()
                }
            case .failure(let err):
                let ac = UIAlertController(title: "再検索エラー", message: err.localizedDescription, preferredStyle: .alert)
                ac.addAction(UIAlertAction(title: "OK", style: .default))
                self.present(ac, animated: true)
            }
        }
    }

    @objc private func shareRoute() {
        var lines: [String] = [
            "\(query.from) → \(query.to)",
            "\(navDateFormatter.string(from: searchDate))  \(route.departureTime) → \(route.arrivalTime)（\(route.totalTime) / \(route.totalPrice) / 乗換\(route.transferCount)回）",
            ""
        ]
        for leg in route.legs {
            let depP = leg.departurePlatform.isEmpty ? "" : "[\(leg.departurePlatform)]"
            let arrP = leg.arrivalPlatform.isEmpty ? "" : "[\(leg.arrivalPlatform)]"
            lines.append("\(leg.departureTime) \(leg.fromStation)\(depP)")
            lines.append("  ↓ \(leg.lineName) \(leg.destination)")
            lines.append("\(leg.arrivalTime) \(leg.toStation)\(arrP)")
        }
        let ac = UIActivityViewController(activityItems: [lines.joined(separator: "\n")], applicationActivities: nil)
        present(ac, animated: true)
    }
}
