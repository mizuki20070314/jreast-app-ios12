import UIKit

final class MoreViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let tableView = UITableView(frame: .zero, style: .grouped)

    private struct WebLinkItem {
        let title: String
        let subtitle: String
        let url: String
    }

    private let webLinks: [WebLinkItem] = [
        WebLinkItem(title: "遅延証明書", subtitle: "JR東日本 首都圏・主要路線の遅延証明", url: "delay_cert"),
        WebLinkItem(title: "どこトレ（列車走行位置）", subtitle: "地方路線・BRTのリアルタイム位置情報", url: "https://doko-train.jp/"),
        WebLinkItem(title: "えきねっと", subtitle: "新幹線・特急のきっぷ予約・空席照会", url: "https://www.eki-net.com/Personal/Top/Index"),
        WebLinkItem(title: "工事に伴う運転変更のお知らせ", subtitle: "JR東日本 計画運休・工事情報", url: "https://www.jreast.co.jp/suspend/"),
        WebLinkItem(title: "JR東日本 運行情報ポータル", subtitle: "公式Webページを開く", url: "https://traininfo.jreast.co.jp/train_info/service.aspx")
    ]

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "もっと見る"

        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.dataSource = self
        tableView.delegate = self
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        applyTheme()
        NotificationCenter.default.addObserver(self, selector: #selector(applyTheme), name: Theme.didChangeNotification, object: nil)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        tableView.reloadData()
    }

    @objc private func applyTheme() {
        view.backgroundColor = Theme.background
        tableView.backgroundColor = Theme.background
        tableView.separatorColor = Theme.separator
        tableView.reloadData()
    }

    func numberOfSections(in tableView: UITableView) -> Int {
        return 3
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch section {
        case 0: return "JR東日本 公式サービス"
        case 1: return "アプリ設定"
        default: return "データ管理・アプリ情報"
        }
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch section {
        case 0: return webLinks.count
        case 1: return 2
        default: return 3
        }
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        cell.backgroundColor = Theme.surface
        cell.textLabel?.textColor = Theme.textPrimary
        cell.detailTextLabel?.textColor = Theme.textSecondary

        switch indexPath.section {
        case 0:
            let item = webLinks[indexPath.row]
            cell.textLabel?.text = item.title
            cell.textLabel?.font = UIFont.boldSystemFont(ofSize: 15)
            cell.detailTextLabel?.text = item.subtitle
            cell.accessoryType = .disclosureIndicator
        case 1:
            if indexPath.row == 0 {
                cell.textLabel?.text = "外観テーマ"
                cell.detailTextLabel?.text = Theme.mode.title
                cell.accessoryType = .disclosureIndicator
            } else {
                cell.textLabel?.text = "運行情報の自動更新"
                let secs = AppStore.shared.autoRefreshSeconds
                cell.detailTextLabel?.text = secs == 0 ? "オフ" : "\(secs / 60)分ごと"
                cell.accessoryType = .disclosureIndicator
            }
        default:
            if indexPath.row == 0 {
                cell.textLabel?.text = "乗換案内の検索履歴を削除"
                cell.detailTextLabel?.text = "保存中: \(AppStore.shared.recentRoutes.count)件"
                cell.textLabel?.textColor = Theme.statusSuspend
            } else if indexPath.row == 1 {
                cell.textLabel?.text = "お気に入り路線・My駅をリセット"
                cell.detailTextLabel?.text = "路線 \(AppStore.shared.favoriteLineIds.count)件 / My駅 \(AppStore.shared.myStations.count)件"
                cell.textLabel?.textColor = Theme.statusSuspend
            } else {
                cell.textLabel?.text = "JR東日本 for iOS 12"
                cell.detailTextLabel?.text = "Version 1.0.0（iOS 12 ネイティブ版）"
                cell.selectionStyle = .none
            }
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        switch indexPath.section {
        case 0:
            let item = webLinks[indexPath.row]
            if item.url == "delay_cert" {
                navigationController?.pushViewController(DelayCertificateViewController(), animated: true)
            } else if let url = URL(string: item.url) {
                navigationController?.pushViewController(WebViewerViewController(url: url, title: item.title), animated: true)
            }
        case 1:
            if indexPath.row == 0 {
                let sheet = UIAlertController(title: "外観テーマ", message: nil, preferredStyle: .actionSheet)
                for m in [ThemeMode.light, ThemeMode.dark] {
                    sheet.addAction(UIAlertAction(title: m.title, style: .default) { _ in
                        Theme.mode = m
                    })
                }
                sheet.addAction(UIAlertAction(title: "キャンセル", style: .cancel))
                present(sheet, animated: true)
            } else {
                let sheet = UIAlertController(title: "運行情報の自動更新", message: nil, preferredStyle: .actionSheet)
                let options: [(String, Int)] = [("オフ", 0), ("1分ごと", 60), ("3分ごと", 180), ("5分ごと", 300)]
                for (title, sec) in options {
                    sheet.addAction(UIAlertAction(title: title, style: .default) { [weak self] _ in
                        AppStore.shared.autoRefreshSeconds = sec
                        self?.tableView.reloadData()
                    })
                }
                sheet.addAction(UIAlertAction(title: "キャンセル", style: .cancel))
                present(sheet, animated: true)
            }
        default:
            if indexPath.row == 0 {
                AppStore.shared.clearHistory()
                tableView.reloadData()
            } else if indexPath.row == 1 {
                let ac = UIAlertController(title: "お気に入りをリセット", message: "よく見る路線とMy駅をすべて削除しますか？", preferredStyle: .alert)
                ac.addAction(UIAlertAction(title: "削除", style: .destructive) { [weak self] _ in
                    AppStore.shared.clearAllFavorites()
                    self?.tableView.reloadData()
                })
                ac.addAction(UIAlertAction(title: "キャンセル", style: .cancel))
                present(ac, animated: true)
            }
        }
    }
}
