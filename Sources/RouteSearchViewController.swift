import UIKit

final class RouteSearchViewController: UIViewController, UITextFieldDelegate, UITableViewDataSource, UITableViewDelegate {
    private enum TopTab: Int {
        case search = 0
        case favorites = 1
        case history = 2
    }

    private var activeTab: TopTab = .search
    private var selectedTimeType: RouteTimeType = .departure
    private var selectedSortOrder: RouteSortOrder = .fastest
    private var useIC: Bool = true
    private var selectedDate = Date()
    private var isViaExpanded = false
    private var isDatePickerVisible = false
    private var isConditionExpanded = false

    // Top JR-style navigation tab strip
    private let topTabBar = UIView()
    private var tabButtons: [UIButton] = []
    private let tabIndicator = UIView()
    private var indicatorLeadingConstraint: NSLayoutConstraint!
    private let topTabSeparator = UIView()

    // Search Form View
    private let searchScrollView = UIScrollView()
    private let contentStack = UIStackView()

    private let stationCard = UIView()
    private let fromField = UITextField()
    private let viaRowContainer = UIView()
    private let viaField = UITextField()
    private let addViaButton = UIButton(type: .system)
    private let toField = UITextField()
    private let swapButton = UIButton(type: .system)
    private let dotConnectorLine = UIView()

    private let timeCard = UIView()
    private var timeTypeButtons: [UIButton] = []
    private let dateDisplayButton = UIButton(type: .system)
    private let nowPillButton = UIButton(type: .system)
    private let datePicker = UIDatePicker()

    private let conditionCard = UIView()
    private let conditionHeaderButton = UIButton(type: .system)
    private let conditionDetailStack = UIStackView()
    private let sortControl = UISegmentedControl(items: ["到着が早い", "料金が安い", "乗換が少ない"])
    private let icControl = UISegmentedControl(items: ["ICカード優先", "きっぷ優先"])

    private let searchButton = UIButton(type: .system)
    private let searchSpinner = UIActivityIndicatorView(style: .white)

    // Favorites & History table
    private let listTableView = UITableView(frame: .zero, style: .plain)
    private let listEmptyLabel = UILabel()
    private let clearHistoryBarButton = UIButton(type: .system)

    private let dateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = Locale(identifier: "ja_JP")
        df.timeZone = TimeZone(identifier: "Asia/Tokyo")
        df.dateFormat = "M月d日(E) HH:mm"
        return df
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "乗換案内"

        setupTopTabBar()
        setupSearchForm()
        setupListTable()
        applyTheme()
        switchTab(to: .search, animated: false)

        NotificationCenter.default.addObserver(self, selector: #selector(applyTheme), name: Theme.didChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(reloadList), name: AppStore.favoritesDidChangeNotification, object: nil)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        listTableView.reloadData()
        updateListEmptyState()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let tabWidth = view.bounds.width / 3.0
        indicatorLeadingConstraint.constant = CGFloat(activeTab.rawValue) * tabWidth
    }

    // MARK: - Top Tab Bar (Android fragment_route_search_navigation_bar style)
    private func setupTopTabBar() {
        topTabBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(topTabBar)

        let stack = UIStackView()
        stack.axis = .horizontal
        stack.distribution = .fillEqually
        stack.translatesAutoresizingMaskIntoConstraints = false
        topTabBar.addSubview(stack)

        let titles = ["経路検索", "よく見る検索", "検索履歴"]
        for (idx, t) in titles.enumerated() {
            let btn = UIButton(type: .system)
            btn.setTitle(t, for: .normal)
            btn.titleLabel?.font = UIFont.boldSystemFont(ofSize: 13)
            btn.tag = idx
            btn.addTarget(self, action: #selector(topTabTapped(_:)), for: .touchUpInside)
            tabButtons.append(btn)
            stack.addArrangedSubview(btn)
        }

        tabIndicator.translatesAutoresizingMaskIntoConstraints = false
        tabIndicator.layer.cornerRadius = 1.5
        topTabBar.addSubview(tabIndicator)

        topTabSeparator.translatesAutoresizingMaskIntoConstraints = false
        topTabBar.addSubview(topTabSeparator)

        indicatorLeadingConstraint = tabIndicator.leadingAnchor.constraint(equalTo: topTabBar.leadingAnchor)

        NSLayoutConstraint.activate([
            topTabBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            topTabBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            topTabBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            topTabBar.heightAnchor.constraint(equalToConstant: 42),

            stack.topAnchor.constraint(equalTo: topTabBar.topAnchor),
            stack.leadingAnchor.constraint(equalTo: topTabBar.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: topTabBar.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: topTabBar.bottomAnchor, constant: -3),

            indicatorLeadingConstraint,
            tabIndicator.bottomAnchor.constraint(equalTo: topTabBar.bottomAnchor, constant: -1),
            tabIndicator.heightAnchor.constraint(equalToConstant: 3),
            tabIndicator.widthAnchor.constraint(equalTo: topTabBar.widthAnchor, multiplier: 1.0 / 3.0),

            topTabSeparator.leadingAnchor.constraint(equalTo: topTabBar.leadingAnchor),
            topTabSeparator.trailingAnchor.constraint(equalTo: topTabBar.trailingAnchor),
            topTabSeparator.bottomAnchor.constraint(equalTo: topTabBar.bottomAnchor),
            topTabSeparator.heightAnchor.constraint(equalToConstant: 0.5)
        ])
    }

    // MARK: - Search Form (Android JR East Card Layout)
    private func setupSearchForm() {
        searchScrollView.keyboardDismissMode = .onDrag
        searchScrollView.alwaysBounceVertical = true
        searchScrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(searchScrollView)

        contentStack.axis = .vertical
        contentStack.spacing = 12
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        searchScrollView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            searchScrollView.topAnchor.constraint(equalTo: topTabBar.bottomAnchor),
            searchScrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            searchScrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            searchScrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStack.topAnchor.constraint(equalTo: searchScrollView.topAnchor, constant: 12),
            contentStack.leadingAnchor.constraint(equalTo: searchScrollView.leadingAnchor, constant: 12),
            contentStack.trailingAnchor.constraint(equalTo: searchScrollView.trailingAnchor, constant: -12),
            contentStack.bottomAnchor.constraint(equalTo: searchScrollView.bottomAnchor, constant: -24),
            contentStack.widthAnchor.constraint(equalTo: searchScrollView.widthAnchor, constant: -24)
        ])

        buildStationCard()
        buildTimeCard()
        buildConditionCard()
        buildSearchButton()
    }

    private func buildStationCard() {
        styleCard(stationCard)

        let cardVStack = UIStackView()
        cardVStack.axis = .vertical
        cardVStack.spacing = 0
        cardVStack.translatesAutoresizingMaskIntoConstraints = false
        stationCard.addSubview(cardVStack)

        // Left vertical connector line behind the station dots
        dotConnectorLine.translatesAutoresizingMaskIntoConstraints = false
        stationCard.addSubview(dotConnectorLine)
        stationCard.sendSubviewToBack(dotConnectorLine)

        let fromRow = makeStationRow(dotColor: Theme.jrPrimary, isHollowDot: false, tagLabel: "出発", field: fromField, placeholder: "出発地を入力（例: 新宿）", pickTag: 1, showRightSwapSpacer: true)
        let sep1 = makeDivider(leading: 36)

        // Collapsible Via Row
        viaRowContainer.isHidden = true
        let viaStack = UIStackView()
        viaStack.axis = .vertical
        viaStack.translatesAutoresizingMaskIntoConstraints = false
        viaRowContainer.addSubview(viaStack)
        let viaInner = makeStationRow(dotColor: Theme.jrPrimaryAccent, isHollowDot: true, tagLabel: "経由", field: viaField, placeholder: "経由駅を入力", pickTag: 3, showRightSwapSpacer: true)
        viaStack.addArrangedSubview(viaInner)
        viaStack.addArrangedSubview(makeDivider(leading: 36))
        NSLayoutConstraint.activate([
            viaStack.topAnchor.constraint(equalTo: viaRowContainer.topAnchor),
            viaStack.leadingAnchor.constraint(equalTo: viaRowContainer.leadingAnchor),
            viaStack.trailingAnchor.constraint(equalTo: viaRowContainer.trailingAnchor),
            viaStack.bottomAnchor.constraint(equalTo: viaRowContainer.bottomAnchor)
        ])

        let toRow = makeStationRow(dotColor: Theme.jrSlate, isHollowDot: false, tagLabel: "到着", field: toField, placeholder: "到着地を入力（例: 東京）", pickTag: 2, showRightSwapSpacer: true)
        let sep2 = makeDivider(leading: 12)

        // Add/Remove Via toggle footer inside station card
        addViaButton.setTitle("＋ 経由駅を追加", for: .normal)
        addViaButton.titleLabel?.font = UIFont.systemFont(ofSize: 13, weight: .medium)
        addViaButton.contentHorizontalAlignment = .left
        addViaButton.contentEdgeInsets = UIEdgeInsets(top: 10, left: 14, bottom: 10, right: 14)
        addViaButton.addTarget(self, action: #selector(toggleViaField), for: .touchUpInside)

        cardVStack.addArrangedSubview(fromRow)
        cardVStack.addArrangedSubview(sep1)
        cardVStack.addArrangedSubview(viaRowContainer)
        cardVStack.addArrangedSubview(toRow)
        cardVStack.addArrangedSubview(sep2)
        cardVStack.addArrangedSubview(addViaButton)

        // Circular swap button floating on the right side
        swapButton.setTitle("⇅", for: .normal)
        swapButton.titleLabel?.font = UIFont.boldSystemFont(ofSize: 18)
        swapButton.layer.cornerRadius = 18
        swapButton.layer.borderWidth = 1
        swapButton.translatesAutoresizingMaskIntoConstraints = false
        swapButton.addTarget(self, action: #selector(swapStations), for: .touchUpInside)
        stationCard.addSubview(swapButton)

        NSLayoutConstraint.activate([
            cardVStack.topAnchor.constraint(equalTo: stationCard.topAnchor, constant: 4),
            cardVStack.leadingAnchor.constraint(equalTo: stationCard.leadingAnchor),
            cardVStack.trailingAnchor.constraint(equalTo: stationCard.trailingAnchor),
            cardVStack.bottomAnchor.constraint(equalTo: stationCard.bottomAnchor),

            dotConnectorLine.leadingAnchor.constraint(equalTo: stationCard.leadingAnchor, constant: 18),
            dotConnectorLine.topAnchor.constraint(equalTo: fromRow.centerYAnchor),
            dotConnectorLine.bottomAnchor.constraint(equalTo: toRow.centerYAnchor),
            dotConnectorLine.widthAnchor.constraint(equalToConstant: 2),

            swapButton.trailingAnchor.constraint(equalTo: stationCard.trailingAnchor, constant: -10),
            swapButton.centerYAnchor.constraint(equalTo: fromRow.bottomAnchor),
            swapButton.widthAnchor.constraint(equalToConstant: 36),
            swapButton.heightAnchor.constraint(equalToConstant: 36)
        ])

        contentStack.addArrangedSubview(stationCard)
    }

    private func makeStationRow(dotColor: UIColor, isHollowDot: Bool, tagLabel: String, field: UITextField, placeholder: String, pickTag: Int, showRightSwapSpacer: Bool) -> UIView {
        let row = UIView()
        row.heightAnchor.constraint(equalToConstant: 50).isActive = true

        let dot = UIView()
        dot.layer.cornerRadius = 5
        if isHollowDot {
            dot.backgroundColor = Theme.surface
            dot.layer.borderWidth = 2
            dot.layer.borderColor = dotColor.cgColor
        } else {
            dot.backgroundColor = dotColor
        }
        dot.translatesAutoresizingMaskIntoConstraints = false
        dot.tag = isHollowDot ? 701 : 702

        let lbl = UILabel()
        lbl.text = tagLabel
        lbl.font = UIFont.boldSystemFont(ofSize: 11)
        lbl.translatesAutoresizingMaskIntoConstraints = false
        lbl.tag = 600

        field.placeholder = placeholder
        field.font = UIFont.systemFont(ofSize: 16, weight: .medium)
        field.borderStyle = .none
        field.clearButtonMode = .whileEditing
        field.returnKeyType = pickTag == 2 ? .search : .next
        field.delegate = self
        field.tag = pickTag
        field.translatesAutoresizingMaskIntoConstraints = false

        let pickBtn = UIButton(type: .system)
        pickBtn.setTitle("駅一覧", for: .normal)
        pickBtn.titleLabel?.font = UIFont.boldSystemFont(ofSize: 11)
        pickBtn.layer.cornerRadius = 11
        pickBtn.contentEdgeInsets = UIEdgeInsets(top: 4, left: 7, bottom: 4, right: 7)
        pickBtn.tag = pickTag
        pickBtn.addTarget(self, action: #selector(pickQuickStation(_:)), for: .touchUpInside)
        pickBtn.translatesAutoresizingMaskIntoConstraints = false

        row.addSubview(dot)
        row.addSubview(lbl)
        row.addSubview(field)
        row.addSubview(pickBtn)

        let rightInset: CGFloat = showRightSwapSpacer ? -52 : -12
        NSLayoutConstraint.activate([
            dot.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 14),
            dot.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            dot.widthAnchor.constraint(equalToConstant: 10),
            dot.heightAnchor.constraint(equalToConstant: 10),

            lbl.leadingAnchor.constraint(equalTo: dot.trailingAnchor, constant: 10),
            lbl.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            lbl.widthAnchor.constraint(equalToConstant: 26),

            field.leadingAnchor.constraint(equalTo: lbl.trailingAnchor, constant: 4),
            field.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            field.trailingAnchor.constraint(equalTo: pickBtn.leadingAnchor, constant: -6),
            field.heightAnchor.constraint(equalToConstant: 40),

            pickBtn.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: rightInset),
            pickBtn.centerYAnchor.constraint(equalTo: row.centerYAnchor)
        ])
        pickBtn.setContentHuggingPriority(.required, for: .horizontal)
        pickBtn.setContentCompressionResistancePriority(.required, for: .horizontal)
        return row
    }

    private func buildTimeCard() {
        styleCard(timeCard)

        let vStack = UIStackView()
        vStack.axis = .vertical
        vStack.spacing = 10
        vStack.translatesAutoresizingMaskIntoConstraints = false
        timeCard.addSubview(vStack)

        // 4 pill buttons: 出発 / 到着 / 始発 / 終電
        let pillRow = UIStackView()
        pillRow.axis = .horizontal
        pillRow.spacing = 6
        pillRow.distribution = .fillEqually

        let types: [RouteTimeType] = [.departure, .arrival, .firstTrain, .lastTrain]
        for (idx, t) in types.enumerated() {
            let btn = UIButton(type: .system)
            btn.setTitle(t.title, for: .normal)
            btn.titleLabel?.font = UIFont.boldSystemFont(ofSize: 13)
            btn.layer.cornerRadius = 15
            btn.layer.borderWidth = 1
            btn.heightAnchor.constraint(equalToConstant: 30).isActive = true
            btn.tag = idx
            btn.addTarget(self, action: #selector(timeTypeTapped(_:)), for: .touchUpInside)
            timeTypeButtons.append(btn)
            pillRow.addArrangedSubview(btn)
        }
        vStack.addArrangedSubview(pillRow)

        // Date display row + 現在時刻 pill
        let dateRow = UIStackView()
        dateRow.axis = .horizontal
        dateRow.spacing = 8
        dateRow.alignment = .center

        dateDisplayButton.contentHorizontalAlignment = .left
        dateDisplayButton.titleLabel?.font = UIFont.boldSystemFont(ofSize: 15)
        dateDisplayButton.heightAnchor.constraint(equalToConstant: 36).isActive = true
        dateDisplayButton.addTarget(self, action: #selector(toggleDatePicker), for: .touchUpInside)

        nowPillButton.setTitle("現在時刻", for: .normal)
        nowPillButton.titleLabel?.font = UIFont.boldSystemFont(ofSize: 12)
        nowPillButton.layer.cornerRadius = 13
        nowPillButton.layer.borderWidth = 1
        nowPillButton.contentEdgeInsets = UIEdgeInsets(top: 5, left: 10, bottom: 5, right: 10)
        nowPillButton.setContentHuggingPriority(.required, for: .horizontal)
        nowPillButton.addTarget(self, action: #selector(resetToNow), for: .touchUpInside)

        dateRow.addArrangedSubview(dateDisplayButton)
        dateRow.addArrangedSubview(nowPillButton)
        vStack.addArrangedSubview(dateRow)

        datePicker.datePickerMode = .dateAndTime
        datePicker.locale = Locale(identifier: "ja_JP")
        datePicker.timeZone = TimeZone(identifier: "Asia/Tokyo")
        datePicker.isHidden = true
        datePicker.addTarget(self, action: #selector(dateChanged), for: .valueChanged)
        vStack.addArrangedSubview(datePicker)

        NSLayoutConstraint.activate([
            vStack.topAnchor.constraint(equalTo: timeCard.topAnchor, constant: 12),
            vStack.leadingAnchor.constraint(equalTo: timeCard.leadingAnchor, constant: 12),
            vStack.trailingAnchor.constraint(equalTo: timeCard.trailingAnchor, constant: -12),
            vStack.bottomAnchor.constraint(equalTo: timeCard.bottomAnchor, constant: -12)
        ])

        updateDateButtonTitle()
        contentStack.addArrangedSubview(timeCard)
    }

    private func buildConditionCard() {
        styleCard(conditionCard)

        let vStack = UIStackView()
        vStack.axis = .vertical
        vStack.spacing = 10
        vStack.translatesAutoresizingMaskIntoConstraints = false
        conditionCard.addSubview(vStack)

        conditionHeaderButton.contentHorizontalAlignment = .left
        conditionHeaderButton.titleLabel?.font = UIFont.systemFont(ofSize: 13, weight: .medium)
        conditionHeaderButton.addTarget(self, action: #selector(toggleConditionSection), for: .touchUpInside)
        vStack.addArrangedSubview(conditionHeaderButton)

        conditionDetailStack.axis = .vertical
        conditionDetailStack.spacing = 8
        conditionDetailStack.isHidden = true

        sortControl.selectedSegmentIndex = 0
        sortControl.addTarget(self, action: #selector(conditionChanged), for: .valueChanged)
        icControl.selectedSegmentIndex = 0
        icControl.addTarget(self, action: #selector(conditionChanged), for: .valueChanged)

        conditionDetailStack.addArrangedSubview(sortControl)
        conditionDetailStack.addArrangedSubview(icControl)
        vStack.addArrangedSubview(conditionDetailStack)

        NSLayoutConstraint.activate([
            vStack.topAnchor.constraint(equalTo: conditionCard.topAnchor, constant: 10),
            vStack.leadingAnchor.constraint(equalTo: conditionCard.leadingAnchor, constant: 12),
            vStack.trailingAnchor.constraint(equalTo: conditionCard.trailingAnchor, constant: -12),
            vStack.bottomAnchor.constraint(equalTo: conditionCard.bottomAnchor, constant: -10)
        ])

        updateConditionHeaderTitle()
        contentStack.addArrangedSubview(conditionCard)
    }

    private func buildSearchButton() {
        searchButton.setTitle("検索する", for: .normal)
        searchButton.titleLabel?.font = UIFont.boldSystemFont(ofSize: 17)
        searchButton.setTitleColor(.white, for: .normal)
        searchButton.backgroundColor = Theme.jrPrimary
        searchButton.layer.cornerRadius = 24
        searchButton.layer.shadowColor = UIColor.black.cgColor
        searchButton.layer.shadowOpacity = 0.14
        searchButton.layer.shadowOffset = CGSize(width: 0, height: 3)
        searchButton.layer.shadowRadius = 5
        searchButton.heightAnchor.constraint(equalToConstant: 48).isActive = true
        searchButton.addTarget(self, action: #selector(performSearch), for: .touchUpInside)

        searchSpinner.translatesAutoresizingMaskIntoConstraints = false
        searchSpinner.hidesWhenStopped = true
        searchButton.addSubview(searchSpinner)
        NSLayoutConstraint.activate([
            searchSpinner.centerYAnchor.constraint(equalTo: searchButton.centerYAnchor),
            searchSpinner.trailingAnchor.constraint(equalTo: searchButton.trailingAnchor, constant: -20)
        ])

        contentStack.addArrangedSubview(searchButton)
    }

    // MARK: - Favorites & History List
    private func setupListTable() {
        listTableView.translatesAutoresizingMaskIntoConstraints = false
        listTableView.dataSource = self
        listTableView.delegate = self
        listTableView.separatorStyle = .none
        listTableView.rowHeight = UITableView.automaticDimension
        listTableView.estimatedRowHeight = 76
        listTableView.isHidden = true
        listTableView.register(RouteListCardCell.self, forCellReuseIdentifier: RouteListCardCell.reuseId)
        view.addSubview(listTableView)

        listEmptyLabel.textAlignment = .center
        listEmptyLabel.numberOfLines = 0
        listEmptyLabel.font = UIFont.systemFont(ofSize: 14)
        listEmptyLabel.isHidden = true
        listEmptyLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(listEmptyLabel)

        NSLayoutConstraint.activate([
            listTableView.topAnchor.constraint(equalTo: topTabBar.bottomAnchor),
            listTableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            listTableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            listTableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            listEmptyLabel.centerXAnchor.constraint(equalTo: listTableView.centerXAnchor),
            listEmptyLabel.centerYAnchor.constraint(equalTo: listTableView.centerYAnchor),
            listEmptyLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            listEmptyLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24)
        ])
    }

    private func styleCard(_ card: UIView) {
        card.layer.cornerRadius = 12
        card.layer.borderWidth = 0.5
        card.layer.shadowColor = UIColor.black.cgColor
        card.layer.shadowOpacity = 0.05
        card.layer.shadowOffset = CGSize(width: 0, height: 1)
        card.layer.shadowRadius = 3
    }

    private func makeDivider(leading: CGFloat) -> UIView {
        let wrap = UIView()
        wrap.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
        let line = UIView()
        line.tag = 800
        line.translatesAutoresizingMaskIntoConstraints = false
        wrap.addSubview(line)
        NSLayoutConstraint.activate([
            line.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: leading),
            line.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -12),
            line.topAnchor.constraint(equalTo: wrap.topAnchor),
            line.bottomAnchor.constraint(equalTo: wrap.bottomAnchor)
        ])
        return wrap
    }

    // MARK: - Theme
    @objc private func applyTheme() {
        let bgColor = Theme.isDark ? Theme.background : Theme.jrCardBg
        view.backgroundColor = bgColor
        searchScrollView.backgroundColor = bgColor
        listTableView.backgroundColor = bgColor

        topTabBar.backgroundColor = Theme.surface
        tabIndicator.backgroundColor = Theme.jrPrimary
        topTabSeparator.backgroundColor = Theme.separator
        updateTopTabButtons()

        for card in [stationCard, timeCard, conditionCard] {
            card.backgroundColor = Theme.surface
            card.layer.borderColor = Theme.separator.cgColor
            recolorSubviews(in: card)
        }

        dotConnectorLine.backgroundColor = Theme.separator
        swapButton.backgroundColor = Theme.surfaceSecondary
        swapButton.layer.borderColor = Theme.separator.cgColor
        swapButton.setTitleColor(Theme.isDark ? Theme.textPrimary : Theme.jrSlate, for: .normal)

        addViaButton.setTitleColor(Theme.jrPrimary, for: .normal)
        dateDisplayButton.setTitleColor(Theme.isDark ? Theme.textPrimary : Theme.jrSlate, for: .normal)
        nowPillButton.backgroundColor = Theme.surfaceSecondary
        nowPillButton.layer.borderColor = Theme.separator.cgColor
        nowPillButton.setTitleColor(Theme.jrPrimary, for: .normal)

        conditionHeaderButton.setTitleColor(Theme.textSecondary, for: .normal)
        sortControl.tintColor = Theme.jrPrimary
        icControl.tintColor = Theme.jrPrimary
        searchButton.backgroundColor = Theme.jrPrimary
        listEmptyLabel.textColor = Theme.textSecondary

        for tf in [fromField, toField, viaField] {
            tf.textColor = Theme.isDark ? Theme.textPrimary : Theme.jrSlate
            tf.attributedPlaceholder = NSAttributedString(
                string: tf.placeholder ?? "",
                attributes: [.foregroundColor: Theme.textSecondary]
            )
            tf.keyboardAppearance = Theme.isDark ? .dark : .default
        }

        updateTimeTypePills()
        listTableView.reloadData()
    }

    private func recolorSubviews(in view: UIView) {
        for sub in view.subviews {
            if let lbl = sub as? UILabel, lbl.tag == 600 {
                lbl.textColor = Theme.textSecondary
            } else if sub.tag == 800 {
                sub.backgroundColor = Theme.separator
            } else if sub.tag == 701 {
                sub.backgroundColor = Theme.surface
            } else if let btn = sub as? UIButton, (1...3).contains(btn.tag) {
                btn.backgroundColor = Theme.surfaceSecondary
                btn.setTitleColor(Theme.jrPrimary, for: .normal)
            }
            recolorSubviews(in: sub)
        }
    }

    private func updateTopTabButtons() {
        for (idx, btn) in tabButtons.enumerated() {
            let selected = (idx == activeTab.rawValue)
            let unselectedColor = Theme.isDark ? Theme.textSecondary : Theme.jrSlate
            btn.setTitleColor(selected ? Theme.jrPrimary : unselectedColor, for: .normal)
        }
    }

    private func updateTimeTypePills() {
        let types: [RouteTimeType] = [.departure, .arrival, .firstTrain, .lastTrain]
        for (idx, btn) in timeTypeButtons.enumerated() {
            let isSel = (types[idx] == selectedTimeType)
            if isSel {
                btn.backgroundColor = Theme.jrPrimary
                btn.setTitleColor(.white, for: .normal)
                btn.layer.borderColor = Theme.jrPrimary.cgColor
            } else {
                btn.backgroundColor = Theme.surfaceSecondary
                btn.setTitleColor(Theme.isDark ? Theme.textPrimary : Theme.jrSlate, for: .normal)
                btn.layer.borderColor = Theme.separator.cgColor
            }
        }
    }

    // MARK: - Actions
    @objc private func topTabTapped(_ sender: UIButton) {
        view.endEditing(true)
        if let tab = TopTab(rawValue: sender.tag) {
            switchTab(to: tab, animated: true)
        }
    }

    private func switchTab(to tab: TopTab, animated: Bool) {
        activeTab = tab
        updateTopTabButtons()
        let tabWidth = view.bounds.width / 3.0
        indicatorLeadingConstraint.constant = CGFloat(tab.rawValue) * tabWidth
        if animated {
            UIView.animate(withDuration: 0.2) { self.topTabBar.layoutIfNeeded() }
        }

        let isSearch = (tab == .search)
        searchScrollView.isHidden = !isSearch
        listTableView.isHidden = isSearch

        if tab == .history && !AppStore.shared.recentRoutes.isEmpty {
            navigationItem.rightBarButtonItem = UIBarButtonItem(title: "履歴削除", style: .plain, target: self, action: #selector(confirmClearHistory))
        } else {
            navigationItem.rightBarButtonItem = nil
        }

        if !isSearch {
            listTableView.reloadData()
        }
        updateListEmptyState()
    }

    private func updateListEmptyState() {
        guard activeTab != .search else {
            listEmptyLabel.isHidden = true
            return
        }
        if activeTab == .favorites {
            let empty = AppStore.shared.favoriteRoutes.isEmpty
            listEmptyLabel.isHidden = !empty
            listEmptyLabel.text = "「よく見る検索」はまだ登録されていません。\n\n経路詳細画面の下部にある\n「このルートを登録」ボタンから追加できます。"
        } else {
            let empty = AppStore.shared.recentRoutes.isEmpty
            listEmptyLabel.isHidden = !empty
            listEmptyLabel.text = "検索履歴はまだありません。\n経路を検索するとここに自動保存されます。"
        }
    }

    @objc private func reloadList() {
        listTableView.reloadData()
        updateListEmptyState()
    }

    @objc private func toggleViaField() {
        isViaExpanded.toggle()
        viaRowContainer.isHidden = !isViaExpanded
        if !isViaExpanded {
            viaField.text = ""
        }
        addViaButton.setTitle(isViaExpanded ? "－ 経由駅を閉じる" : "＋ 経由駅を追加", for: .normal)
    }

    @objc private func swapStations() {
        let tmp = fromField.text
        fromField.text = toField.text
        toField.text = tmp
    }

    @objc private func timeTypeTapped(_ sender: UIButton) {
        let types: [RouteTimeType] = [.departure, .arrival, .firstTrain, .lastTrain]
        guard sender.tag >= 0 && sender.tag < types.count else { return }
        selectedTimeType = types[sender.tag]
        updateTimeTypePills()
        updateDateButtonTitle()
    }

    @objc private func toggleDatePicker() {
        view.endEditing(true)
        isDatePickerVisible.toggle()
        datePicker.isHidden = !isDatePickerVisible
        updateDateButtonTitle()
    }

    @objc private func resetToNow() {
        selectedDate = Date()
        datePicker.date = selectedDate
        updateDateButtonTitle()
    }

    @objc private func dateChanged() {
        selectedDate = datePicker.date
        updateDateButtonTitle()
    }

    private func updateDateButtonTitle() {
        let arrow = isDatePickerVisible ? "▲" : "▼"
        let prefix: String
        switch selectedTimeType {
        case .firstTrain: prefix = "始発"
        case .lastTrain: prefix = "終電"
        case .arrival: prefix = "到着"
        case .departure: prefix = "出発"
        }
        dateDisplayButton.setTitle("\(dateFormatter.string(from: selectedDate)) \(prefix)  \(arrow)", for: .normal)
    }

    @objc private func toggleConditionSection() {
        view.endEditing(true)
        isConditionExpanded.toggle()
        conditionDetailStack.isHidden = !isConditionExpanded
        updateConditionHeaderTitle()
    }

    @objc private func conditionChanged() {
        switch sortControl.selectedSegmentIndex {
        case 1: selectedSortOrder = .cheapest
        case 2: selectedSortOrder = .fewestTransfers
        default: selectedSortOrder = .fastest
        }
        useIC = (icControl.selectedSegmentIndex == 0)
        updateConditionHeaderTitle()
    }

    private func updateConditionHeaderTitle() {
        let icText = useIC ? "IC優先" : "きっぷ優先"
        let arrow = isConditionExpanded ? "▲" : "▼"
        conditionHeaderButton.setTitle("検索条件：\(selectedSortOrder.title) ・ \(icText)  \(arrow)", for: .normal)
    }

    @objc private func pickQuickStation(_ sender: UIButton) {
        view.endEditing(true)
        let targetField: UITextField = sender.tag == 1 ? fromField : (sender.tag == 2 ? toField : viaField)
        let sheet = UIAlertController(title: "駅を選択（My駅・主要駅）", message: nil, preferredStyle: .actionSheet)

        var candidates: [String] = AppStore.shared.myStations.map { $0.name }
        for st in AppStore.majorStations where !candidates.contains(st.name) {
            candidates.append(st.name)
        }
        for name in candidates.prefix(12) {
            sheet.addAction(UIAlertAction(title: name, style: .default) { _ in
                targetField.text = name
            })
        }
        sheet.addAction(UIAlertAction(title: "キャンセル", style: .cancel))
        if let pop = sheet.popoverPresentationController {
            pop.sourceView = sender
            pop.sourceRect = sender.bounds
        }
        present(sheet, animated: true)
    }

    @objc private func confirmClearHistory() {
        let ac = UIAlertController(title: "検索履歴の削除", message: "すべての検索履歴を削除しますか？", preferredStyle: .alert)
        ac.addAction(UIAlertAction(title: "削除", style: .destructive) { [weak self] _ in
            AppStore.shared.clearHistory()
            self?.navigationItem.rightBarButtonItem = nil
            self?.reloadList()
        })
        ac.addAction(UIAlertAction(title: "キャンセル", style: .cancel))
        present(ac, animated: true)
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        if textField == fromField {
            toField.becomeFirstResponder()
        } else if textField == toField {
            textField.resignFirstResponder()
            performSearch()
        } else {
            textField.resignFirstResponder()
        }
        return true
    }

    @objc private func performSearch() {
        view.endEditing(true)
        let from = (fromField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let to = (toField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let via = isViaExpanded ? (viaField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines) : ""
        guard !from.isEmpty, !to.isEmpty else {
            showAlert(title: "入力不足", message: "出発地と到着地を入力してください。")
            return
        }
        let query = RouteSearchQuery(
            from: from,
            to: to,
            via: via,
            timeType: selectedTimeType,
            sortOrder: selectedSortOrder,
            useIC: useIC
        )
        executeSearch(query: query, date: selectedDate)
    }

    private func executeSearch(query: RouteSearchQuery, date: Date) {
        searchButton.isEnabled = false
        searchSpinner.startAnimating()
        RouteSearchService.shared.searchRoutes(query: query, date: date) { [weak self] result in
            guard let self = self else { return }
            self.searchButton.isEnabled = true
            self.searchSpinner.stopAnimating()
            switch result {
            case .success(let routes):
                AppStore.shared.addRecentRoute(query)
                self.listTableView.reloadData()
                let vc = RouteResultsViewController(query: query, searchDate: date, routes: routes)
                self.navigationController?.pushViewController(vc, animated: true)
            case .failure(let err):
                self.showAlert(title: "検索エラー", message: err.localizedDescription)
            }
        }
    }

    private func showAlert(title: String, message: String) {
        let ac = UIAlertController(title: title, message: message, preferredStyle: .alert)
        ac.addAction(UIAlertAction(title: "OK", style: .default))
        present(ac, animated: true)
    }

    // MARK: - Favorites & History TableView
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if activeTab == .favorites { return AppStore.shared.favoriteRoutes.count }
        if activeTab == .history { return AppStore.shared.recentRoutes.count }
        return 0
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: RouteListCardCell.reuseId, for: indexPath) as! RouteListCardCell
        if activeTab == .favorites {
            let fav = AppStore.shared.favoriteRoutes[indexPath.row]
            cell.configure(from: fav.from, to: fav.to, via: fav.via, subtitle: fav.lineSummary.isEmpty ? "現在時刻で出発検索" : fav.lineSummary, buttonTitle: "今すぐGO！")
            cell.onQuickGo = { [weak self] in
                let q = RouteSearchQuery(from: fav.from, to: fav.to, via: fav.via, timeType: .departure, sortOrder: fav.sortOrder, useIC: fav.useIC)
                self?.executeSearch(query: q, date: Date())
            }
        } else {
            let item = AppStore.shared.recentRoutes[indexPath.row]
            let sub = "\(item.sortOrder.title) ・ \(item.useIC ? "IC優先" : "きっぷ優先")"
            cell.configure(from: item.from, to: item.to, via: item.via, subtitle: sub, buttonTitle: "今すぐGO！")
            cell.onQuickGo = { [weak self] in
                let q = RouteSearchQuery(from: item.from, to: item.to, via: item.via, timeType: .departure, sortOrder: item.sortOrder, useIC: item.useIC)
                self?.executeSearch(query: q, date: Date())
            }
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if activeTab == .favorites {
            let fav = AppStore.shared.favoriteRoutes[indexPath.row]
            let q = RouteSearchQuery(from: fav.from, to: fav.to, via: fav.via, timeType: .departure, sortOrder: fav.sortOrder, useIC: fav.useIC)
            executeSearch(query: q, date: Date())
        } else if activeTab == .history {
            let item = AppStore.shared.recentRoutes[indexPath.row]
            fromField.text = item.from
            toField.text = item.to
            if !item.via.isEmpty {
                isViaExpanded = true
                viaRowContainer.isHidden = false
                viaField.text = item.via
                addViaButton.setTitle("－ 経由駅を閉じる", for: .normal)
            }
            switchTab(to: .search, animated: true)
        }
    }

    func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        guard editingStyle == .delete else { return }
        if activeTab == .favorites {
            AppStore.shared.removeFavoriteRoute(at: indexPath.row)
        } else if activeTab == .history {
            AppStore.shared.removeRecentRoute(at: indexPath.row)
        }
        reloadList()
    }
}

final class RouteListCardCell: UITableViewCell {
    static let reuseId = "RouteListCardCell"
    var onQuickGo: (() -> Void)?

    private let card = UIView()
    private let routeLabel = UILabel()
    private let subLabel = UILabel()
    private let goButton = UIButton(type: .system)

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear
        contentView.backgroundColor = .clear

        card.layer.cornerRadius = 12
        card.layer.borderWidth = 0.5
        card.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(card)

        routeLabel.font = UIFont.boldSystemFont(ofSize: 15)
        routeLabel.numberOfLines = 1
        routeLabel.translatesAutoresizingMaskIntoConstraints = false

        subLabel.font = UIFont.systemFont(ofSize: 12)
        subLabel.numberOfLines = 2
        subLabel.translatesAutoresizingMaskIntoConstraints = false

        goButton.titleLabel?.font = UIFont.boldSystemFont(ofSize: 12)
        goButton.setTitleColor(.white, for: .normal)
        goButton.backgroundColor = Theme.jrPrimary
        goButton.layer.cornerRadius = 15
        goButton.contentEdgeInsets = UIEdgeInsets(top: 6, left: 10, bottom: 6, right: 10)
        goButton.translatesAutoresizingMaskIntoConstraints = false
        goButton.addTarget(self, action: #selector(goTapped), for: .touchUpInside)

        card.addSubview(routeLabel)
        card.addSubview(subLabel)
        card.addSubview(goButton)

        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 6),
            card.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),
            card.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12),
            card.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -4),

            routeLabel.topAnchor.constraint(equalTo: card.topAnchor, constant: 12),
            routeLabel.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 12),
            routeLabel.trailingAnchor.constraint(lessThanOrEqualTo: goButton.leadingAnchor, constant: -8),

            subLabel.topAnchor.constraint(equalTo: routeLabel.bottomAnchor, constant: 4),
            subLabel.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 12),
            subLabel.trailingAnchor.constraint(lessThanOrEqualTo: goButton.leadingAnchor, constant: -8),
            subLabel.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -12),

            goButton.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -10),
            goButton.centerYAnchor.constraint(equalTo: card.centerYAnchor),
            goButton.heightAnchor.constraint(equalToConstant: 30)
        ])
        goButton.setContentHuggingPriority(.required, for: .horizontal)
        goButton.setContentCompressionResistancePriority(.required, for: .horizontal)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(from: String, to: String, via: String, subtitle: String, buttonTitle: String) {
        card.backgroundColor = Theme.surface
        card.layer.borderColor = Theme.separator.cgColor
        let viaStr = via.isEmpty ? "" : "（経由: \(via)）"
        routeLabel.text = "\(from)  →  \(to)\(viaStr)"
        routeLabel.textColor = Theme.isDark ? Theme.textPrimary : Theme.jrSlate
        subLabel.text = subtitle
        subLabel.textColor = Theme.textSecondary
        goButton.setTitle(buttonTitle, for: .normal)
    }

    @objc private func goTapped() {
        onQuickGo?()
    }
}
