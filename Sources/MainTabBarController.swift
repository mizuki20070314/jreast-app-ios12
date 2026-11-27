import UIKit

final class MainTabBarController: UITabBarController {
    override func viewDidLoad() {
        super.viewDidLoad()
        setupTabs()
        applyTheme()
        NotificationCenter.default.addObserver(self, selector: #selector(applyTheme), name: Theme.didChangeNotification, object: nil)
    }

    private func setupTabs() {
        // Order & labels match the official JR East Android screenshots:
        // 経路検索 | 運行状況 | 駅情報 | もっと見る
        let routeVC = RouteSearchViewController()
        let routeNav = ThemedNavigationController(rootViewController: routeVC)
        routeNav.tabBarItem = UITabBarItem(title: "経路検索", image: VectorIcons.routeIcon(), tag: 0)

        let statusVC = OperationStatusViewController()
        let statusNav = ThemedNavigationController(rootViewController: statusVC)
        statusNav.tabBarItem = UITabBarItem(title: "運行状況", image: VectorIcons.trainIcon(), tag: 1)

        let stationVC = StationSearchViewController()
        let stationNav = ThemedNavigationController(rootViewController: stationVC)
        stationNav.tabBarItem = UITabBarItem(title: "駅情報", image: VectorIcons.stationIcon(), tag: 2)

        let moreVC = MoreViewController()
        let moreNav = ThemedNavigationController(rootViewController: moreVC)
        moreNav.tabBarItem = UITabBarItem(title: "もっと見る", image: VectorIcons.moreIcon(), tag: 3)

        viewControllers = [routeNav, statusNav, stationNav, moreNav]
    }

    @objc private func applyTheme() {
        tabBar.isTranslucent = false
        tabBar.barTintColor = Theme.tabBarBackground
        tabBar.tintColor = Theme.jrPrimary
        if #available(iOS 10.0, *) {
            tabBar.unselectedItemTintColor = Theme.textSecondary
        }
        view.backgroundColor = Theme.background
        setNeedsStatusBarAppearanceUpdate()
    }

    override var preferredStatusBarStyle: UIStatusBarStyle {
        return .lightContent
    }

    override var childForStatusBarStyle: UIViewController? {
        return nil
    }
}
