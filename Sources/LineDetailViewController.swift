import UIKit

final class LineDetailViewController: UIViewController {
    private let item: LineStatusItem
    private let scrollView = UIScrollView()
    private let stackView = UIStackView()
    private let spinner = UIActivityIndicatorView(style: .gray)
    private var favBarButton: UIBarButtonItem!

    init(item: LineStatusItem) {
        self.item = item
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = item.lineName
        view.backgroundColor = Theme.background

        favBarButton = UIBarButtonItem(image: VectorIcons.starIcon(filled: AppStore.shared.isFavoriteLine(item.id)), style: .plain, target: self, action: #selector(toggleFav))
        let webBtn = UIBarButtonItem(title: "公式Web", style: .plain, target: self, action: #selector(openOfficialWeb))
        navigationItem.rightBarButtonItems = [webBtn, favBarButton]

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        stackView.axis = .vertical
        stackView.spacing = 12
        stackView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stackView)

        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.startAnimating()
        view.addSubview(spinner)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            stackView.topAnchor.constraint(equalTo: scrollView.topAnchor, constant: 12),
            stackView.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor, constant: 12),
            stackView.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor, constant: -12),
            stackView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: -20),
            stackView.widthAnchor.constraint(equalTo: scrollView.widthAnchor, constant: -24),

            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])

        loadDetail()
    }

    @objc private func toggleFav() {
        AppStore.shared.toggleFavoriteLine(item.id)
        favBarButton.image = VectorIcons.starIcon(filled: AppStore.shared.isFavoriteLine(item.id))
    }

    @objc private func openOfficialWeb() {
        guard let url = URL(string: item.detailURL) else { return }
        navigationController?.pushViewController(WebViewerViewController(url: url, title: item.lineName), animated: true)
    }

    @objc private func openDelayCert() {
        navigationController?.pushViewController(DelayCertificateViewController(), animated: true)
    }

    private func loadDetail() {
        TrainInfoService.shared.fetchLineDetail(url: item.detailURL, lineName: item.lineName) { [weak self] result in
            guard let self = self else { return }
            self.spinner.stopAnimating()
            switch result {
            case .success(let detail):
                self.render(detail: detail)
            case .failure(let err):
                let card = self.makeCard(title: "読み込みエラー", badge: nil, badgeColor: nil, body: err.localizedDescription)
                self.stackView.addArrangedSubview(card)
            }
        }
    }

    private func render(detail: LineDetail) {
        stackView.arrangedSubviews.forEach { $0.removeFromSuperview() }

        let headerLbl = UILabel()
        headerLbl.font = UIFont.systemFont(ofSize: 12)
        headerLbl.textColor = Theme.textSecondary
        headerLbl.text = detail.updatedAt.isEmpty ? item.area.fullTitle : "\(item.area.fullTitle)  •  \(detail.updatedAt)"
        stackView.addArrangedSubview(headerLbl)

        for st in detail.statuses {
            let card = makeCard(title: "運行情報・運休情報", badge: st.label, badgeColor: st.kind.color, body: st.body)
            stackView.addArrangedSubview(card)
        }

        let transferCard = makeCard(title: "振替輸送情報", badge: nil, badgeColor: nil, body: detail.transferInfo)
        stackView.addArrangedSubview(transferCard)

        let certBtn = UIButton(type: .system)
        certBtn.setTitle("遅延証明書を確認する", for: .normal)
        certBtn.titleLabel?.font = UIFont.boldSystemFont(ofSize: 15)
        certBtn.backgroundColor = Theme.accent
        certBtn.setTitleColor(.white, for: .normal)
        certBtn.layer.cornerRadius = 8
        certBtn.heightAnchor.constraint(equalToConstant: 44).isActive = true
        certBtn.addTarget(self, action: #selector(openDelayCert), for: .touchUpInside)
        stackView.addArrangedSubview(certBtn)
    }

    private func makeCard(title: String, badge: String?, badgeColor: UIColor?, body: String) -> UIView {
        let card = UIView()
        card.backgroundColor = Theme.surface
        card.layer.cornerRadius = 10
        card.layer.borderWidth = 1
        card.layer.borderColor = Theme.separator.cgColor

        let vStack = UIStackView()
        vStack.axis = .vertical
        vStack.spacing = 8
        vStack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(vStack)

        let topRow = UIStackView()
        topRow.axis = .horizontal
        topRow.spacing = 8
        topRow.alignment = .center

        let titleLbl = UILabel()
        titleLbl.font = UIFont.boldSystemFont(ofSize: 14)
        titleLbl.textColor = Theme.textPrimary
        titleLbl.text = title
        topRow.addArrangedSubview(titleLbl)

        if let badge = badge, let badgeColor = badgeColor {
            let b = UILabel()
            b.font = UIFont.boldSystemFont(ofSize: 12)
            b.textColor = .white
            b.backgroundColor = badgeColor
            b.layer.cornerRadius = 5
            b.clipsToBounds = true
            b.text = "  \(badge)  "
            b.setContentHuggingPriority(.required, for: .horizontal)
            topRow.addArrangedSubview(b)
        }
        vStack.addArrangedSubview(topRow)

        let bodyLbl = UILabel()
        bodyLbl.font = UIFont.systemFont(ofSize: 14)
        bodyLbl.textColor = Theme.textPrimary
        bodyLbl.numberOfLines = 0
        bodyLbl.text = body
        vStack.addArrangedSubview(bodyLbl)

        NSLayoutConstraint.activate([
            vStack.topAnchor.constraint(equalTo: card.topAnchor, constant: 12),
            vStack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 12),
            vStack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -12),
            vStack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -12)
        ])
        return card
    }
}

final class DelayCertificateViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private var rows: [DelayCertificateRow] = []
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let refreshControl = UIRefreshControl()
    private let emptyLabel = UILabel()

    init() {
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "遅延証明書"
        view.backgroundColor = Theme.background
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "公式Web", style: .plain, target: self, action: #selector(openWeb))

        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.dataSource = self
        tableView.delegate = self
        tableView.backgroundColor = Theme.background
        tableView.separatorColor = Theme.separator
        tableView.tableFooterView = UIView()
        refreshControl.addTarget(self, action: #selector(loadData), for: .valueChanged)
        tableView.refreshControl = refreshControl
        view.addSubview(tableView)

        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 0
        emptyLabel.font = UIFont.systemFont(ofSize: 14)
        emptyLabel.textColor = Theme.textSecondary
        emptyLabel.text = "遅延証明書を読み込み中..."
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(emptyLabel)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            emptyLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            emptyLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            emptyLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24)
        ])

        loadData()
    }

    @objc private func openWeb() {
        guard let url = URL(string: "https://traininfo.jreast.co.jp/delay_certificate/") else { return }
        navigationController?.pushViewController(WebViewerViewController(url: url, title: "遅延証明書"), animated: true)
    }

    @objc private func loadData() {
        TrainInfoService.shared.fetchDelayCertificates { [weak self] result in
            guard let self = self else { return }
            self.refreshControl.endRefreshing()
            switch result {
            case .success(let list):
                // Sort rows with issued certificates first
                self.rows = list.sorted { ($0.slots.isEmpty ? 1 : 0) < ($1.slots.isEmpty ? 1 : 0) }
                self.tableView.reloadData()
                self.emptyLabel.isHidden = !self.rows.isEmpty
                if self.rows.isEmpty {
                    self.emptyLabel.text = "現在発行されている遅延証明書はありません。"
                }
            case .failure(let err):
                self.emptyLabel.isHidden = false
                self.emptyLabel.text = "読み込みに失敗しました: \(err.localizedDescription)"
            }
        }
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return rows.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let id = "DelayCertCell"
        let cell = tableView.dequeueReusableCell(withIdentifier: id) ?? UITableViewCell(style: .subtitle, reuseIdentifier: id)
        let row = rows[indexPath.row]
        cell.backgroundColor = Theme.surface
        cell.textLabel?.textColor = Theme.textPrimary
        cell.textLabel?.font = UIFont.boldSystemFont(ofSize: 15)
        let prefix = row.lineCode.isEmpty ? "" : "[\(row.lineCode)] "
        cell.textLabel?.text = "\(prefix)\(row.lineName)"

        if row.slots.isEmpty {
            cell.detailTextLabel?.text = "発行なし"
            cell.detailTextLabel?.textColor = Theme.textSecondary
            cell.accessoryType = .none
        } else {
            let summary = row.slots.map { "\($0.timeWindow): \($0.minutesText)" }.joined(separator: " / ")
            cell.detailTextLabel?.text = summary
            cell.detailTextLabel?.textColor = Theme.statusDelay
            cell.detailTextLabel?.numberOfLines = 2
            cell.accessoryType = .disclosureIndicator
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let row = rows[indexPath.row]
        guard !row.slots.isEmpty else { return }

        if row.slots.count == 1, let url = URL(string: row.slots[0].certURL) {
            navigationController?.pushViewController(WebViewerViewController(url: url, title: "\(row.lineName) 遅延証明書"), animated: true)
            return
        }

        let sheet = UIAlertController(title: "\(row.lineName) 遅延証明書", message: "表示する時間帯を選択してください", preferredStyle: .actionSheet)
        for slot in row.slots {
            sheet.addAction(UIAlertAction(title: "\(slot.timeWindow)（\(slot.minutesText)）", style: .default) { [weak self] _ in
                guard let url = URL(string: slot.certURL) else { return }
                self?.navigationController?.pushViewController(WebViewerViewController(url: url, title: "\(row.lineName) 遅延証明書"), animated: true)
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
