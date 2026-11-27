import UIKit

final class RouteSearchViewController: UIViewController, UITextFieldDelegate {
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()

    private let fromField = UITextField()
    private let toField = UITextField()
    private let viaField = UITextField()
    private let timeTypeControl = UISegmentedControl(items: ["出発", "到着", "始発", "終電"])
    private let dateButton = UIButton(type: .system)
    private let datePicker = UIDatePicker()
    private let sortControl = UISegmentedControl(items: ["早い", "安い", "乗換少"])
    private let icControl = UISegmentedControl(items: ["IC優先", "きっぷ"])
    private let searchButton = UIButton(type: .system)
    private let historyStack = UIStackView()
    private let historyTitle = UILabel()
    private let spinner = UIActivityIndicatorView(style: .white)

    private var selectedDate = Date()
    private var isDatePickerVisible = false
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
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "現在時刻", style: .plain, target: self, action: #selector(resetToNow))

        setupUI()
        applyTheme()
        reloadHistory()

        NotificationCenter.default.addObserver(self, selector: #selector(applyTheme), name: Theme.didChangeNotification, object: nil)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reloadHistory()
    }

    private func setupUI() {
        scrollView.keyboardDismissMode = .onDrag
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        contentStack.axis = .vertical
        contentStack.spacing = 12
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.topAnchor, constant: 12),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor, constant: 12),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor, constant: -12),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: -24),
            contentStack.widthAnchor.constraint(equalTo: scrollView.widthAnchor, constant: -24)
        ])

        // Station Input Card
        let inputCard = makeCard()
        let inputRow = UIStackView()
        inputRow.axis = .horizontal
        inputRow.spacing = 8
        inputRow.alignment = .center
        inputRow.translatesAutoresizingMaskIntoConstraints = false
        inputCard.addSubview(inputRow)

        let fieldsStack = UIStackView()
        fieldsStack.axis = .vertical
        fieldsStack.spacing = 8

        configureField(fromField, placeholder: "出発駅（例: 新宿）", tag: 1)
        configureField(toField, placeholder: "到着駅（例: 東京）", tag: 2)
        configureField(viaField, placeholder: "経由駅（任意）", tag: 3)

        fieldsStack.addArrangedSubview(makeFieldRow(label: "出発", field: fromField, pickTag: 1))
        fieldsStack.addArrangedSubview(makeFieldRow(label: "到着", field: toField, pickTag: 2))
        fieldsStack.addArrangedSubview(makeFieldRow(label: "経由", field: viaField, pickTag: 3))

        let swapBtn = UIButton(type: .system)
        swapBtn.setTitle("⇅", for: .normal)
        swapBtn.titleLabel?.font = UIFont.boldSystemFont(ofSize: 20)
        swapBtn.layer.cornerRadius = 18
        swapBtn.widthAnchor.constraint(equalToConstant: 36).isActive = true
        swapBtn.heightAnchor.constraint(equalToConstant: 36).isActive = true
        swapBtn.addTarget(self, action: #selector(swapStations), for: .touchUpInside)
        swapBtn.tag = 999

        inputRow.addArrangedSubview(fieldsStack)
        inputRow.addArrangedSubview(swapBtn)

        NSLayoutConstraint.activate([
            inputRow.topAnchor.constraint(equalTo: inputCard.topAnchor, constant: 10),
            inputRow.leadingAnchor.constraint(equalTo: inputCard.leadingAnchor, constant: 10),
            inputRow.trailingAnchor.constraint(equalTo: inputCard.trailingAnchor, constant: -10),
            inputRow.bottomAnchor.constraint(equalTo: inputCard.bottomAnchor, constant: -10)
        ])
        contentStack.addArrangedSubview(inputCard)

        // Options Card
        let optCard = makeCard()
        let optStack = UIStackView()
        optStack.axis = .vertical
        optStack.spacing = 10
        optStack.translatesAutoresizingMaskIntoConstraints = false
        optCard.addSubview(optStack)

        timeTypeControl.selectedSegmentIndex = 0
        optStack.addArrangedSubview(timeTypeControl)

        dateButton.contentHorizontalAlignment = .left
        dateButton.titleLabel?.font = UIFont.systemFont(ofSize: 14, weight: .medium)
        dateButton.heightAnchor.constraint(equalToConstant: 36).isActive = true
        dateButton.layer.cornerRadius = 6
        dateButton.contentEdgeInsets = UIEdgeInsets(top: 0, left: 10, bottom: 0, right: 10)
        dateButton.addTarget(self, action: #selector(toggleDatePicker), for: .touchUpInside)
        updateDateButtonTitle()
        optStack.addArrangedSubview(dateButton)

        datePicker.datePickerMode = .dateAndTime
        datePicker.locale = Locale(identifier: "ja_JP")
        datePicker.timeZone = TimeZone(identifier: "Asia/Tokyo")
        datePicker.isHidden = true
        datePicker.addTarget(self, action: #selector(dateChanged), for: .valueChanged)
        optStack.addArrangedSubview(datePicker)

        let row2 = UIStackView()
        row2.axis = .horizontal
        row2.spacing = 8
        row2.distribution = .fillEqually
        sortControl.selectedSegmentIndex = 0
        icControl.selectedSegmentIndex = 0
        row2.addArrangedSubview(sortControl)
        row2.addArrangedSubview(icControl)
        optStack.addArrangedSubview(row2)

        NSLayoutConstraint.activate([
            optStack.topAnchor.constraint(equalTo: optCard.topAnchor, constant: 10),
            optStack.leadingAnchor.constraint(equalTo: optCard.leadingAnchor, constant: 10),
            optStack.trailingAnchor.constraint(equalTo: optCard.trailingAnchor, constant: -10),
            optStack.bottomAnchor.constraint(equalTo: optCard.bottomAnchor, constant: -10)
        ])
        contentStack.addArrangedSubview(optCard)

        // Search Button
        searchButton.setTitle("経路を検索", for: .normal)
        searchButton.titleLabel?.font = UIFont.boldSystemFont(ofSize: 16)
        searchButton.setTitleColor(.white, for: .normal)
        searchButton.layer.cornerRadius = 10
        searchButton.heightAnchor.constraint(equalToConstant: 46).isActive = true
        searchButton.addTarget(self, action: #selector(performSearch), for: .touchUpInside)
        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.hidesWhenStopped = true
        searchButton.addSubview(spinner)
        NSLayoutConstraint.activate([
            spinner.centerYAnchor.constraint(equalTo: searchButton.centerYAnchor),
            spinner.trailingAnchor.constraint(equalTo: searchButton.trailingAnchor, constant: -16)
        ])
        contentStack.addArrangedSubview(searchButton)

        // History Section
        historyTitle.text = "最近の検索履歴"
        historyTitle.font = UIFont.boldSystemFont(ofSize: 13)
        contentStack.addArrangedSubview(historyTitle)

        historyStack.axis = .vertical
        historyStack.spacing = 8
        contentStack.addArrangedSubview(historyStack)
    }

    private func makeCard() -> UIView {
        let v = UIView()
        v.layer.cornerRadius = 10
        v.layer.borderWidth = 1
        v.tag = 500
        return v
    }

    private func configureField(_ tf: UITextField, placeholder: String, tag: Int) {
        tf.placeholder = placeholder
        tf.font = UIFont.systemFont(ofSize: 15)
        tf.borderStyle = .none
        tf.layer.cornerRadius = 6
        tf.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 8, height: 1))
        tf.leftViewMode = .always
        tf.clearButtonMode = .whileEditing
        tf.returnKeyType = tag == 2 ? .search : .next
        tf.delegate = self
        tf.tag = tag
        tf.heightAnchor.constraint(equalToConstant: 36).isActive = true
    }

    private func makeFieldRow(label: String, field: UITextField, pickTag: Int) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.spacing = 6
        row.alignment = .center

        let lbl = UILabel()
        lbl.text = label
        lbl.font = UIFont.boldSystemFont(ofSize: 12)
        lbl.widthAnchor.constraint(equalToConstant: 30).isActive = true
        lbl.tag = 600

        let pickBtn = UIButton(type: .system)
        pickBtn.setTitle("駅", for: .normal)
        pickBtn.titleLabel?.font = UIFont.boldSystemFont(ofSize: 12)
        pickBtn.layer.cornerRadius = 6
        pickBtn.widthAnchor.constraint(equalToConstant: 30).isActive = true
        pickBtn.heightAnchor.constraint(equalToConstant: 32).isActive = true
        pickBtn.tag = pickTag
        pickBtn.addTarget(self, action: #selector(pickQuickStation(_:)), for: .touchUpInside)

        row.addArrangedSubview(lbl)
        row.addArrangedSubview(field)
        row.addArrangedSubview(pickBtn)
        return row
    }

    @objc private func applyTheme() {
        view.backgroundColor = Theme.background
        searchButton.backgroundColor = Theme.accent
        timeTypeControl.tintColor = Theme.accent
        sortControl.tintColor = Theme.accent
        icControl.tintColor = Theme.accent
        dateButton.backgroundColor = Theme.inputBackground
        dateButton.setTitleColor(Theme.textPrimary, for: .normal)
        historyTitle.textColor = Theme.textSecondary

        for tf in [fromField, toField, viaField] {
            tf.backgroundColor = Theme.inputBackground
            tf.textColor = Theme.textPrimary
            tf.attributedPlaceholder = NSAttributedString(
                string: tf.placeholder ?? "",
                attributes: [.foregroundColor: Theme.textSecondary]
            )
            tf.keyboardAppearance = Theme.isDark ? .dark : .default
        }

        for sub in contentStack.arrangedSubviews where sub.tag == 500 {
            sub.backgroundColor = Theme.surface
            sub.layer.borderColor = Theme.separator.cgColor
            styleNestedSubviews(sub)
        }
        reloadHistory()
    }

    private func styleNestedSubviews(_ view: UIView) {
        for sub in view.subviews {
            if let lbl = sub as? UILabel, lbl.tag == 600 {
                lbl.textColor = Theme.textSecondary
            } else if let btn = sub as? UIButton, btn.tag == 999 {
                btn.backgroundColor = Theme.surfaceSecondary
                btn.setTitleColor(Theme.accent, for: .normal)
            } else if let btn = sub as? UIButton, (1...3).contains(btn.tag) {
                btn.backgroundColor = Theme.surfaceSecondary
                btn.setTitleColor(Theme.accent, for: .normal)
            }
            styleNestedSubviews(sub)
        }
    }

    @objc private func resetToNow() {
        selectedDate = Date()
        datePicker.date = selectedDate
        updateDateButtonTitle()
    }

    @objc private func swapStations() {
        let tmp = fromField.text
        fromField.text = toField.text
        toField.text = tmp
    }

    @objc private func toggleDatePicker() {
        view.endEditing(true)
        isDatePickerVisible.toggle()
        datePicker.isHidden = !isDatePickerVisible
        updateDateButtonTitle()
    }

    @objc private func dateChanged() {
        selectedDate = datePicker.date
        updateDateButtonTitle()
    }

    private func updateDateButtonTitle() {
        let arrow = isDatePickerVisible ? "▲" : "▼"
        dateButton.setTitle("日時: \(dateFormatter.string(from: selectedDate))  \(arrow)", for: .normal)
    }

    @objc private func pickQuickStation(_ sender: UIButton) {
        view.endEditing(true)
        let targetField: UITextField = sender.tag == 1 ? fromField : (sender.tag == 2 ? toField : viaField)
        let sheet = UIAlertController(title: "駅を選択", message: nil, preferredStyle: .actionSheet)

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

    private func currentTimeType() -> RouteTimeType {
        switch timeTypeControl.selectedSegmentIndex {
        case 1: return .arrival
        case 2: return .firstTrain
        case 3: return .lastTrain
        default: return .departure
        }
    }

    private func currentSortOrder() -> RouteSortOrder {
        switch sortControl.selectedSegmentIndex {
        case 1: return .cheapest
        case 2: return .fewestTransfers
        default: return .fastest
        }
    }

    @objc private func performSearch() {
        view.endEditing(true)
        let from = (fromField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let to = (toField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let via = (viaField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !from.isEmpty, !to.isEmpty else {
            showAlert(title: "入力不足", message: "出発駅と到着駅を入力してください。")
            return
        }
        let query = RouteSearchQuery(
            from: from,
            to: to,
            via: via,
            timeType: currentTimeType(),
            sortOrder: currentSortOrder(),
            useIC: icControl.selectedSegmentIndex == 0
        )
        executeSearch(query: query)
    }

    private func executeSearch(query: RouteSearchQuery) {
        searchButton.isEnabled = false
        spinner.startAnimating()
        RouteSearchService.shared.searchRoutes(query: query, date: selectedDate) { [weak self] result in
            guard let self = self else { return }
            self.searchButton.isEnabled = true
            self.spinner.stopAnimating()
            switch result {
            case .success(let routes):
                AppStore.shared.addRecentRoute(query)
                self.reloadHistory()
                let vc = RouteResultsViewController(query: query, routes: routes)
                self.navigationController?.pushViewController(vc, animated: true)
            case .failure(let err):
                self.showAlert(title: "検索エラー", message: err.localizedDescription)
            }
        }
    }

    private func reloadHistory() {
        historyStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let items = AppStore.shared.recentRoutes
        historyTitle.isHidden = items.isEmpty
        for (idx, q) in items.prefix(8).enumerated() {
            let btn = UIButton(type: .system)
            let viaText = q.via.isEmpty ? "" : "（経由: \(q.via)）"
            btn.setTitle("\(q.from)  →  \(q.to)\(viaText)", for: .normal)
            btn.contentHorizontalAlignment = .left
            btn.titleLabel?.font = UIFont.systemFont(ofSize: 14, weight: .medium)
            btn.backgroundColor = Theme.surface
            btn.setTitleColor(Theme.textPrimary, for: .normal)
            btn.layer.cornerRadius = 8
            btn.layer.borderWidth = 1
            btn.layer.borderColor = Theme.separator.cgColor
            btn.contentEdgeInsets = UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
            btn.tag = idx
            btn.addTarget(self, action: #selector(historyTapped(_:)), for: .touchUpInside)
            historyStack.addArrangedSubview(btn)
        }
    }

    @objc private func historyTapped(_ sender: UIButton) {
        let items = AppStore.shared.recentRoutes
        guard sender.tag >= 0 && sender.tag < items.count else { return }
        let q = items[sender.tag]
        fromField.text = q.from
        toField.text = q.to
        viaField.text = q.via
        executeSearch(query: q)
    }

    private func showAlert(title: String, message: String) {
        let ac = UIAlertController(title: title, message: message, preferredStyle: .alert)
        ac.addAction(UIAlertAction(title: "OK", style: .default))
        present(ac, animated: true)
    }
}

final class RouteResultsViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let query: RouteSearchQuery
    private let routes: [RouteResult]
    private let tableView = UITableView(frame: .zero, style: .plain)

    init(query: RouteSearchQuery, routes: [RouteResult]) {
        self.query = query
        self.routes = routes
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "\(query.from) → \(query.to)"
        view.backgroundColor = Theme.background

        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.dataSource = self
        tableView.delegate = self
        tableView.backgroundColor = Theme.background
        tableView.separatorStyle = .none
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 112
        tableView.register(RouteSummaryCell.self, forCellReuseIdentifier: RouteSummaryCell.reuseId)
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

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
        let vc = RouteDetailViewController(query: query, route: routes[indexPath.row])
        navigationController?.pushViewController(vc, animated: true)
    }
}

final class RouteSummaryCell: UITableViewCell {
    static let reuseId = "RouteSummaryCell"

    private let card = UIView()
    private let headerLabel = UILabel()
    private let timeLabel = UILabel()
    private let metaLabel = UILabel()
    private let linesLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear
        contentView.backgroundColor = .clear

        card.layer.cornerRadius = 10
        card.layer.borderWidth = 1
        card.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(card)

        let stack = UIStackView(arrangedSubviews: [headerLabel, timeLabel, metaLabel, linesLabel])
        stack.axis = .vertical
        stack.spacing = 5
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)

        headerLabel.font = UIFont.boldSystemFont(ofSize: 12)
        timeLabel.font = UIFont.boldSystemFont(ofSize: 18)
        metaLabel.font = UIFont.systemFont(ofSize: 13, weight: .medium)
        linesLabel.font = UIFont.systemFont(ofSize: 12)
        linesLabel.numberOfLines = 2

        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 6),
            card.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 10),
            card.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -10),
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

        var tags: [String] = ["ルート\(route.index)"]
        if route.isFast { tags.append("【早】") }
        if route.isCheap { tags.append("【安】") }
        if route.isEasy { tags.append("【楽】") }
        headerLabel.text = tags.joined(separator: " ")
        headerLabel.textColor = Theme.accent

        timeLabel.text = "\(route.departureTime) → \(route.arrivalTime)（\(route.totalTime)）"
        timeLabel.textColor = Theme.textPrimary

        let fareLabel = useIC ? "IC" : "きっぷ"
        let distText = route.distance.isEmpty ? "" : "  •  \(route.distance)"
        metaLabel.text = "乗換 \(route.transferCount)回  •  \(fareLabel) \(route.totalPrice)\(distText)"
        metaLabel.textColor = Theme.textPrimary

        let railNames = route.legs.map { $0.lineName }.filter { !$0.isEmpty }
        linesLabel.text = railNames.joined(separator: " → ")
        linesLabel.textColor = Theme.textSecondary
    }
}

final class RouteDetailViewController: UIViewController {
    private let query: RouteSearchQuery
    private let route: RouteResult
    private let scrollView = UIScrollView()
    private let stackView = UIStackView()

    init(query: RouteSearchQuery, route: RouteResult) {
        self.query = query
        self.route = route
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "ルート\(route.index) 詳細"
        view.backgroundColor = Theme.background

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        stackView.axis = .vertical
        stackView.spacing = 10
        stackView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stackView)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            stackView.topAnchor.constraint(equalTo: scrollView.topAnchor, constant: 12),
            stackView.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor, constant: 12),
            stackView.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor, constant: -12),
            stackView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: -24),
            stackView.widthAnchor.constraint(equalTo: scrollView.widthAnchor, constant: -24)
        ])

        renderRoute()
    }

    private func renderRoute() {
        // Summary card
        let sumCard = makeCard()
        let sumStack = UIStackView()
        sumStack.axis = .vertical
        sumStack.spacing = 4
        sumStack.translatesAutoresizingMaskIntoConstraints = false
        sumCard.addSubview(sumStack)

        let titleLbl = UILabel()
        titleLbl.font = UIFont.boldSystemFont(ofSize: 18)
        titleLbl.textColor = Theme.textPrimary
        titleLbl.text = "\(route.departureTime) → \(route.arrivalTime)（\(route.totalTime)）"

        let subLbl = UILabel()
        subLbl.font = UIFont.systemFont(ofSize: 14, weight: .medium)
        subLbl.textColor = Theme.accent
        subLbl.text = "運賃 \(route.totalPrice)  •  乗換 \(route.transferCount)回  •  \(route.distance)"

        sumStack.addArrangedSubview(titleLbl)
        sumStack.addArrangedSubview(subLbl)

        if !route.commuterPasses.isEmpty {
            let passLbl = UILabel()
            passLbl.font = UIFont.systemFont(ofSize: 12)
            passLbl.textColor = Theme.textSecondary
            passLbl.numberOfLines = 0
            let passText = route.commuterPasses.map { "\($0.months): \($0.price)" }.joined(separator: " / ")
            passLbl.text = "定期代目安: \(passText)"
            sumStack.addArrangedSubview(passLbl)
        }

        pin(sumStack, in: sumCard, inset: 12)
        stackView.addArrangedSubview(sumCard)

        // Each leg card
        for (idx, leg) in route.legs.enumerated() {
            let card = makeCard()
            let v = UIStackView()
            v.axis = .vertical
            v.spacing = 6
            v.translatesAutoresizingMaskIntoConstraints = false
            card.addSubview(v)

            let depRow = UILabel()
            depRow.font = UIFont.boldSystemFont(ofSize: 15)
            depRow.textColor = Theme.textPrimary
            let depPlat = leg.departurePlatform.isEmpty ? "" : " [\(leg.departurePlatform)発]"
            depRow.text = "● \(leg.departureTime)  \(leg.fromStation)\(depPlat)"
            v.addArrangedSubview(depRow)

            // Line strip
            let lineBox = UIView()
            lineBox.backgroundColor = Theme.surfaceSecondary
            lineBox.layer.cornerRadius = 6

            let stripe = UIView()
            stripe.backgroundColor = leg.isWalk ? UIColor.gray : Theme.lineColor(forCode: "", name: leg.lineName)
            stripe.layer.cornerRadius = 2
            stripe.translatesAutoresizingMaskIntoConstraints = false

            let lineStack = UIStackView()
            lineStack.axis = .vertical
            lineStack.spacing = 3
            lineStack.translatesAutoresizingMaskIntoConstraints = false

            let railLbl = UILabel()
            railLbl.font = UIFont.boldSystemFont(ofSize: 14)
            railLbl.textColor = Theme.textPrimary
            railLbl.numberOfLines = 0
            let destPart = leg.destination.isEmpty ? "" : "（\(leg.destination)）"
            railLbl.text = "\(leg.lineName)\(destPart)"
            lineStack.addArrangedSubview(railLbl)

            var detailParts: [String] = []
            if !leg.fareText.isEmpty { detailParts.append("運賃 \(leg.fareText)") }
            if !leg.expFareText.isEmpty { detailParts.append(leg.expFareText) }
            if !leg.walkNote.isEmpty { detailParts.append("乗車位置: \(leg.walkNote)") }
            if !leg.stops.isEmpty { detailParts.append("途中停車 \(leg.stops.count)駅") }
            if !detailParts.isEmpty {
                let meta = UILabel()
                meta.font = UIFont.systemFont(ofSize: 12)
                meta.textColor = Theme.textSecondary
                meta.numberOfLines = 0
                meta.text = detailParts.joined(separator: "  •  ")
                lineStack.addArrangedSubview(meta)
            }

            if !leg.stops.isEmpty {
                let stopsText = leg.stops.map { s in
                    s.departureTime.isEmpty ? s.name : "\(s.departureTime) \(s.name)"
                }.joined(separator: " → ")
                let stopsLbl = UILabel()
                stopsLbl.font = UIFont.systemFont(ofSize: 11)
                stopsLbl.textColor = Theme.textSecondary
                stopsLbl.numberOfLines = 0
                stopsLbl.text = "停車駅: \(stopsText)"
                lineStack.addArrangedSubview(stopsLbl)
            }

            lineBox.addSubview(stripe)
            lineBox.addSubview(lineStack)
            NSLayoutConstraint.activate([
                stripe.leadingAnchor.constraint(equalTo: lineBox.leadingAnchor, constant: 8),
                stripe.topAnchor.constraint(equalTo: lineBox.topAnchor, constant: 8),
                stripe.bottomAnchor.constraint(equalTo: lineBox.bottomAnchor, constant: -8),
                stripe.widthAnchor.constraint(equalToConstant: 4),

                lineStack.leadingAnchor.constraint(equalTo: stripe.trailingAnchor, constant: 8),
                lineStack.trailingAnchor.constraint(equalTo: lineBox.trailingAnchor, constant: -8),
                lineStack.topAnchor.constraint(equalTo: lineBox.topAnchor, constant: 8),
                lineStack.bottomAnchor.constraint(equalTo: lineBox.bottomAnchor, constant: -8)
            ])
            v.addArrangedSubview(lineBox)

            let arrRow = UILabel()
            arrRow.font = UIFont.boldSystemFont(ofSize: 15)
            arrRow.textColor = (idx == route.legs.count - 1) ? Theme.accent : Theme.textPrimary
            let arrPlat = leg.arrivalPlatform.isEmpty ? "" : " [\(leg.arrivalPlatform)着]"
            let marker = (idx == route.legs.count - 1) ? "■" : "○"
            arrRow.text = "\(marker) \(leg.arrivalTime)  \(leg.toStation)\(arrPlat)"
            v.addArrangedSubview(arrRow)

            pin(v, in: card, inset: 12)
            stackView.addArrangedSubview(card)
        }
    }

    private func makeCard() -> UIView {
        let v = UIView()
        v.backgroundColor = Theme.surface
        v.layer.cornerRadius = 10
        v.layer.borderWidth = 1
        v.layer.borderColor = Theme.separator.cgColor
        return v
    }

    private func pin(_ child: UIView, in parent: UIView, inset: CGFloat) {
        NSLayoutConstraint.activate([
            child.topAnchor.constraint(equalTo: parent.topAnchor, constant: inset),
            child.leadingAnchor.constraint(equalTo: parent.leadingAnchor, constant: inset),
            child.trailingAnchor.constraint(equalTo: parent.trailingAnchor, constant: -inset),
            child.bottomAnchor.constraint(equalTo: parent.bottomAnchor, constant: -inset)
        ])
    }
}
