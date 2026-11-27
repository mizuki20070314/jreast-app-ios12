import UIKit

final class TimetableViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let station: StationInfo
    private let direction: StationLineDirection
    private var isHoliday: Bool
    private var timetable: TimetableData?
    private var countdownTimer: Timer?

    private let daySegment = UISegmentedControl(items: ["平日", "土曜・休日"])
    private let boardCard = UIView()
    private let boardTitleLabel = UILabel()
    private let boardStack = UIStackView()
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let spinner = UIActivityIndicatorView(style: .gray)

    init(station: StationInfo, direction: StationLineDirection) {
        self.station = station
        self.direction = direction
        let cal = Calendar(identifier: .gregorian)
        let weekday = cal.component(.weekday, from: Date())
        self.isHoliday = (weekday == 1 || weekday == 7)
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "\(station.name) \(direction.lineName)"
        view.backgroundColor = Theme.background
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "凡例", style: .plain, target: self, action: #selector(showLegend))

        setupUI()
        loadTimetable()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            self?.refreshDepartureBoard()
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        countdownTimer?.invalidate()
        countdownTimer = nil
    }

    private func setupUI() {
        let topBar = UIView()
        topBar.backgroundColor = Theme.surface
        topBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(topBar)

        let dirLbl = UILabel()
        dirLbl.text = direction.direction
        dirLbl.font = UIFont.systemFont(ofSize: 12, weight: .medium)
        dirLbl.textColor = Theme.textSecondary
        dirLbl.numberOfLines = 2
        dirLbl.translatesAutoresizingMaskIntoConstraints = false
        topBar.addSubview(dirLbl)

        daySegment.selectedSegmentIndex = isHoliday ? 1 : 0
        daySegment.tintColor = Theme.accent
        daySegment.addTarget(self, action: #selector(dayChanged), for: .valueChanged)
        daySegment.translatesAutoresizingMaskIntoConstraints = false
        topBar.addSubview(daySegment)

        // Live departure board card
        boardCard.backgroundColor = Theme.jrDeepSlate
        boardCard.layer.cornerRadius = 10
        boardCard.translatesAutoresizingMaskIntoConstraints = false
        topBar.addSubview(boardCard)

        boardTitleLabel.text = "次の発車（発車標）"
        boardTitleLabel.font = UIFont.boldSystemFont(ofSize: 11)
        boardTitleLabel.textColor = UIColor(hex: 0xA8DFC0)
        boardTitleLabel.translatesAutoresizingMaskIntoConstraints = false
        boardCard.addSubview(boardTitleLabel)

        boardStack.axis = .vertical
        boardStack.spacing = 4
        boardStack.translatesAutoresizingMaskIntoConstraints = false
        boardCard.addSubview(boardStack)

        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.dataSource = self
        tableView.delegate = self
        tableView.backgroundColor = Theme.background
        tableView.separatorColor = Theme.separator
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 56
        tableView.tableFooterView = UIView()
        tableView.register(TimetableHourCell.self, forCellReuseIdentifier: TimetableHourCell.reuseId)
        view.addSubview(tableView)

        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.hidesWhenStopped = true
        view.addSubview(spinner)

        NSLayoutConstraint.activate([
            topBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            topBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            topBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            dirLbl.topAnchor.constraint(equalTo: topBar.topAnchor, constant: 8),
            dirLbl.leadingAnchor.constraint(equalTo: topBar.leadingAnchor, constant: 12),
            dirLbl.trailingAnchor.constraint(equalTo: topBar.trailingAnchor, constant: -12),

            daySegment.topAnchor.constraint(equalTo: dirLbl.bottomAnchor, constant: 6),
            daySegment.leadingAnchor.constraint(equalTo: topBar.leadingAnchor, constant: 12),
            daySegment.trailingAnchor.constraint(equalTo: topBar.trailingAnchor, constant: -12),
            daySegment.heightAnchor.constraint(equalToConstant: 28),

            boardCard.topAnchor.constraint(equalTo: daySegment.bottomAnchor, constant: 8),
            boardCard.leadingAnchor.constraint(equalTo: topBar.leadingAnchor, constant: 10),
            boardCard.trailingAnchor.constraint(equalTo: topBar.trailingAnchor, constant: -10),
            boardCard.bottomAnchor.constraint(equalTo: topBar.bottomAnchor, constant: -8),

            boardTitleLabel.topAnchor.constraint(equalTo: boardCard.topAnchor, constant: 8),
            boardTitleLabel.leadingAnchor.constraint(equalTo: boardCard.leadingAnchor, constant: 10),
            boardTitleLabel.trailingAnchor.constraint(equalTo: boardCard.trailingAnchor, constant: -10),

            boardStack.topAnchor.constraint(equalTo: boardTitleLabel.bottomAnchor, constant: 4),
            boardStack.leadingAnchor.constraint(equalTo: boardCard.leadingAnchor, constant: 10),
            boardStack.trailingAnchor.constraint(equalTo: boardCard.trailingAnchor, constant: -10),
            boardStack.bottomAnchor.constraint(equalTo: boardCard.bottomAnchor, constant: -8),

            tableView.topAnchor.constraint(equalTo: topBar.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            spinner.centerXAnchor.constraint(equalTo: tableView.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: tableView.centerYAnchor)
        ])
    }

    @objc private func dayChanged() {
        isHoliday = (daySegment.selectedSegmentIndex == 1)
        loadTimetable()
    }

    private func loadTimetable() {
        let targetURL = (isHoliday ? direction.holidayURL : direction.weekdayURL) ?? direction.weekdayURL ?? direction.holidayURL
        guard let urlStr = targetURL else { return }
        spinner.startAnimating()
        TimetableService.shared.fetchTimetable(
            url: urlStr,
            stationName: station.name,
            lineDirection: "\(direction.lineName) \(direction.direction)",
            isHoliday: isHoliday
        ) { [weak self] result in
            guard let self = self else { return }
            self.spinner.stopAnimating()
            switch result {
            case .success(let data):
                self.timetable = data
                self.refreshDepartureBoard()
                self.tableView.reloadData()
                self.scrollToCurrentHour()
            case .failure(let err):
                let ac = UIAlertController(title: "取得エラー", message: err.localizedDescription, preferredStyle: .alert)
                ac.addAction(UIAlertAction(title: "OK", style: .default))
                self.present(ac, animated: true)
            }
        }
    }

    private func currentJSTMinutes() -> (hour: Int, minute: Int, total: Int) {
        let cal = Calendar(identifier: .gregorian)
        let comps = cal.dateComponents(in: TimeZone(identifier: "Asia/Tokyo") ?? .current, from: Date())
        let h = comps.hour ?? 12
        let m = comps.minute ?? 0
        let adjH = h < 3 ? h + 24 : h
        return (h, m, adjH * 60 + m)
    }

    private func refreshDepartureBoard() {
        boardStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        guard let tt = timetable else { return }

        let now = currentJSTMinutes()
        let allEntries = tt.entriesByHour.flatMap { $0.entries }
        let upcoming = allEntries.filter { $0.totalMinutes >= now.total }.prefix(3)

        if upcoming.isEmpty {
            let lbl = UILabel()
            lbl.text = "本日の運転は終了しました"
            lbl.font = UIFont.systemFont(ofSize: 13)
            lbl.textColor = .white
            boardStack.addArrangedSubview(lbl)
            return
        }

        for entry in upcoming {
            let diff = entry.totalMinutes - now.total
            let countdown = diff == 0 ? "間もなく" : "あと\(diff)分"
            let timeStr = String(format: "%02d:%02d", entry.hour, entry.minute)
            let trainType = tt.trainName(for: entry.trainMark)
            let dest = tt.destinationName(for: entry.destMark)
            let destStr = dest.isEmpty ? "" : " \(dest)行"

            let row = UIButton(type: .system)
            row.contentHorizontalAlignment = .left
            row.titleLabel?.font = UIFont.monospacedDigitSystemFont(ofSize: 13, weight: .semibold)
            let color: UIColor = entry.colorClass == "txt_red" ? UIColor(hex: 0xFF8A80) : (entry.colorClass == "txt_blue" ? UIColor(hex: 0x80D8FF) : UIColor(hex: 0xFFE57F))
            row.setTitleColor(color, for: .normal)
            row.setTitle("\(timeStr)  \(trainType)\(destStr)   [\(countdown)]", for: .normal)
            if let url = entry.trainDetailURL {
                row.accessibilityHint = url
                row.addTarget(self, action: #selector(boardTrainTapped(_:)), for: .touchUpInside)
            }
            boardStack.addArrangedSubview(row)
        }
    }

    @objc private func boardTrainTapped(_ sender: UIButton) {
        guard let url = sender.accessibilityHint else { return }
        navigationController?.pushViewController(TrainDetailViewController(url: url), animated: true)
    }

    private func scrollToCurrentHour() {
        guard let tt = timetable else { return }
        let nowHour = currentJSTMinutes().hour
        if let idx = tt.entriesByHour.firstIndex(where: { $0.hour >= nowHour }) {
            let ip = IndexPath(row: idx, section: 0)
            tableView.scrollToRow(at: ip, at: .top, animated: false)
        }
    }

    @objc private func showLegend() {
        guard let tt = timetable else { return }
        var lines: [String] = []
        if !tt.trainLegend.isEmpty {
            lines.append("【列車種別】")
            for (k, v) in tt.trainLegend.sorted(by: { $0.key < $1.key }) {
                lines.append("  \(k) = \(v)")
            }
        }
        if !tt.destLegend.isEmpty {
            lines.append("【行き先】")
            for (k, v) in tt.destLegend.sorted(by: { $0.key < $1.key }) {
                lines.append("  \(k) = \(v)")
            }
        }
        if !tt.miscLegend.isEmpty {
            lines.append("【注意マーク】")
            lines.append("  " + tt.miscLegend.joined(separator: " / "))
        }
        let msg = lines.isEmpty ? "凡例情報はありません。" : lines.joined(separator: "\n")
        let ac = UIAlertController(title: "時刻表 凡例", message: msg, preferredStyle: .alert)
        ac.addAction(UIAlertAction(title: "閉じる", style: .default))
        present(ac, animated: true)
    }

    // MARK: - TableView
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return timetable?.entriesByHour.count ?? 0
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: TimetableHourCell.reuseId, for: indexPath) as! TimetableHourCell
        if let row = timetable?.entriesByHour[indexPath.row] {
            let isCurrent = (row.hour == currentJSTMinutes().hour)
            cell.configure(hour: row.hour, entries: row.entries, isCurrentHour: isCurrent)
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard let tt = timetable else { return }
        let row = tt.entriesByHour[indexPath.row]
        let sheet = UIAlertController(title: "\(row.hour)時台の発車列車", message: "列車を選択すると停車駅一覧を表示します", preferredStyle: .actionSheet)
        for entry in row.entries {
            let tStr = String(format: "%02d:%02d", entry.hour, entry.minute)
            let kind = tt.trainName(for: entry.trainMark)
            let dest = tt.destinationName(for: entry.destMark)
            let label = dest.isEmpty ? "\(tStr)  \(kind)" : "\(tStr)  \(kind)（\(dest)行）"
            sheet.addAction(UIAlertAction(title: label, style: .default) { [weak self] _ in
                if let url = entry.trainDetailURL {
                    self?.navigationController?.pushViewController(TrainDetailViewController(url: url), animated: true)
                }
            })
        }
        sheet.addAction(UIAlertAction(title: "キャンセル", style: .cancel))
        if let pop = sheet.popoverPresentationController {
            pop.sourceView = tableView
            pop.sourceRect = tableView.rectForRow(at: indexPath)
        }
        present(sheet, animated: true)
    }
}

final class TimetableHourCell: UITableViewCell {
    static let reuseId = "TimetableHourCell"
    private let hourLabel = UILabel()
    private let minutesLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)

        hourLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 16, weight: .bold)
        hourLabel.textAlignment = .center
        hourLabel.layer.cornerRadius = 6
        hourLabel.clipsToBounds = true
        hourLabel.translatesAutoresizingMaskIntoConstraints = false

        minutesLabel.numberOfLines = 0
        minutesLabel.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(hourLabel)
        contentView.addSubview(minutesLabel)

        NSLayoutConstraint.activate([
            hourLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 10),
            hourLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 10),
            hourLabel.widthAnchor.constraint(equalToConstant: 40),
            hourLabel.heightAnchor.constraint(equalToConstant: 32),

            minutesLabel.leadingAnchor.constraint(equalTo: hourLabel.trailingAnchor, constant: 10),
            minutesLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -10),
            minutesLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 10),
            minutesLabel.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -10)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(hour: Int, entries: [TimetableEntry], isCurrentHour: Bool) {
        backgroundColor = isCurrentHour ? Theme.surfaceSecondary : Theme.surface
        contentView.backgroundColor = backgroundColor
        hourLabel.text = "\(hour)時"
        hourLabel.backgroundColor = isCurrentHour ? Theme.accent : Theme.surfaceSecondary
        hourLabel.textColor = isCurrentHour ? .white : Theme.textPrimary

        let attr = NSMutableAttributedString()
        for (i, e) in entries.enumerated() {
            if i > 0 { attr.append(NSAttributedString(string: "   ")) }
            let color: UIColor
            switch e.colorClass {
            case "txt_red": color = UIColor(hex: 0xD93B52)
            case "txt_blue": color = UIColor(hex: 0x1A73E8)
            case "txt_green": color = Theme.jrGreen
            default: color = Theme.textPrimary
            }
            let minText = String(format: "%02d", e.minute)
            let mark = (e.trainMark.isEmpty ? "" : e.trainMark) + (e.destMark.isEmpty || e.destMark == "無印" ? "" : e.destMark)
            let full = mark.isEmpty ? minText : "\(minText)(\(mark))"
            let piece = NSAttributedString(string: full, attributes: [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 15, weight: e.colorClass == "txt_black" ? .regular : .semibold),
                .foregroundColor: color
            ])
            attr.append(piece)
        }
        minutesLabel.attributedText = attr
    }
}

final class TrainDetailViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let urlString: String
    private var detail: TrainStopDetail?
    private let headerLabel = UILabel()
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let spinner = UIActivityIndicatorView(style: .gray)

    init(url: String) {
        self.urlString = url
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "停車駅一覧"
        view.backgroundColor = Theme.background

        headerLabel.font = UIFont.systemFont(ofSize: 13)
        headerLabel.textColor = Theme.textSecondary
        headerLabel.numberOfLines = 0
        headerLabel.backgroundColor = Theme.surface
        headerLabel.translatesAutoresizingMaskIntoConstraints = false

        let headerBox = UIView()
        headerBox.backgroundColor = Theme.surface
        headerBox.translatesAutoresizingMaskIntoConstraints = false
        headerBox.addSubview(headerLabel)
        view.addSubview(headerBox)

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
            headerBox.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            headerBox.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            headerBox.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            headerLabel.topAnchor.constraint(equalTo: headerBox.topAnchor, constant: 10),
            headerLabel.leadingAnchor.constraint(equalTo: headerBox.leadingAnchor, constant: 12),
            headerLabel.trailingAnchor.constraint(equalTo: headerBox.trailingAnchor, constant: -12),
            headerLabel.bottomAnchor.constraint(equalTo: headerBox.bottomAnchor, constant: -10),

            tableView.topAnchor.constraint(equalTo: headerBox.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])

        TimetableService.shared.fetchTrainDetail(url: urlString) { [weak self] result in
            guard let self = self else { return }
            self.spinner.stopAnimating()
            switch result {
            case .success(let d):
                self.detail = d
                self.title = d.title.isEmpty ? "停車駅一覧" : d.title
                var info: [String] = []
                if !d.trainNumber.isEmpty { info.append("列車番号: \(d.trainNumber)") }
                if !d.facilities.isEmpty { info.append("設備: " + d.facilities.joined(separator: " / ")) }
                self.headerLabel.text = info.isEmpty ? d.title : info.joined(separator: "\n")
                self.tableView.reloadData()
            case .failure(let err):
                self.headerLabel.text = "読み込みエラー: \(err.localizedDescription)"
            }
        }
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return detail?.stops.count ?? 0
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let id = "TrainStopCell"
        let cell = tableView.dequeueReusableCell(withIdentifier: id) ?? UITableViewCell(style: .value1, reuseIdentifier: id)
        guard let stop = detail?.stops[indexPath.row] else { return cell }
        cell.backgroundColor = Theme.surface
        cell.textLabel?.textColor = Theme.textPrimary
        cell.textLabel?.font = UIFont.boldSystemFont(ofSize: 15)
        let plat = stop.platform.isEmpty ? "" : "（\(stop.platform)番線）"
        cell.textLabel?.text = "\(stop.stationName)\(plat)"

        let times = [stop.arrivalTime, stop.departureTime].filter { !$0.isEmpty }.joined(separator: " / ")
        cell.detailTextLabel?.text = times
        cell.detailTextLabel?.textColor = Theme.accent
        cell.detailTextLabel?.font = UIFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        cell.accessoryType = stop.stationCode != nil ? .disclosureIndicator : .none
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard let stop = detail?.stops[indexPath.row], let code = stop.stationCode else { return }
        let st = StationInfo(code: code, name: stop.stationName, reading: "", prefecture: "", lines: [])
        navigationController?.pushViewController(StationDetailViewController(station: st), animated: true)
    }
}
