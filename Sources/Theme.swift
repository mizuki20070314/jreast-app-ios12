import UIKit

enum ThemeMode: String {
    case light
    case dark

    var title: String {
        switch self {
        case .light: return "ライト"
        case .dark: return "ダーク"
        }
    }
}

final class Theme {
    static let didChangeNotification = Notification.Name("JREastAppThemeDidChange")

    static var mode: ThemeMode {
        get {
            let raw = UserDefaults.standard.string(forKey: "jreast.themeMode") ?? ThemeMode.light.rawValue
            return ThemeMode(rawValue: raw) ?? .light
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: "jreast.themeMode")
            NotificationCenter.default.post(name: didChangeNotification, object: nil)
        }
    }

    static var isDark: Bool { mode == .dark }

    // Brand colors (aligned with official JR East Android palette)
    static let jrGreen = UIColor(hex: 0x00833E)
    static let jrPrimary = UIColor(hex: 0x58A573)
    static let jrAccentGreen = UIColor(hex: 0x58A573)
    static let jrSlate = UIColor(hex: 0x34525F)
    static let jrDeepSlate = UIColor(hex: 0x224652)
    static let jrPrimaryAccent = UIColor(hex: 0x667984)
    static let jrCardBg = UIColor(hex: 0xEFEFF4)
    static let jrCardSecondary = UIColor(hex: 0xF9F9FD)

    // Route badge colors (Fast / Cheap / Easy / First Station)
    static let badgeFast = UIColor(hex: 0x3BA6D9)
    static let badgeCheap = UIColor(hex: 0xF0A218)
    static let badgeEasy = UIColor(hex: 0x58A573)
    static let badgeFirstStation = UIColor(hex: 0x7CC9F7)

    // Semantic status colors
    static let statusNormal = UIColor(hex: 0x58A573)
    static let statusDelay = UIColor(hex: 0xE19F37)
    static let statusSuspend = UIColor(hex: 0xE3596E)
    static let statusInfo = UIColor(hex: 0x1D9EBF)

    // Dynamic palette (Dark mode matches true-black Android JR East screenshots)
    static var background: UIColor { isDark ? UIColor(hex: 0x000000) : UIColor(hex: 0xEFF2F5) }
    static var surface: UIColor { isDark ? UIColor(hex: 0x0E1012) : UIColor(hex: 0xFFFFFF) }
    static var surfaceSecondary: UIColor { isDark ? UIColor(hex: 0x1B1F22) : UIColor(hex: 0xF5F7FA) }
    static var navBarBackground: UIColor { isDark ? UIColor(hex: 0x000000) : jrGreen }
    static var tabBarBackground: UIColor { isDark ? UIColor(hex: 0x000000) : UIColor(hex: 0xFFFFFF) }
    static var textPrimary: UIColor { isDark ? UIColor(hex: 0xF5F7F8) : UIColor(hex: 0x1C252C) }
    static var textSecondary: UIColor { isDark ? UIColor(hex: 0x99ABB5) : UIColor(hex: 0x5A6A75) }
    static var separator: UIColor { isDark ? UIColor(hex: 0x262B2F) : UIColor(hex: 0xDCE2E8) }
    static var accent: UIColor { isDark ? UIColor(hex: 0x58A573) : jrGreen }
    static var inputBackground: UIColor { isDark ? UIColor(hex: 0x1B1F22) : UIColor(hex: 0xF0F3F6) }
    static var capsuleBackground: UIColor { isDark ? UIColor(hex: 0x2E3033) : UIColor(hex: 0xEAECEF) }
    static var gridLine: UIColor { isDark ? UIColor(hex: 0x1F2225) : UIColor(hex: 0xE3E8EC) }

    static func lineSymbol(for name: String) -> String {
        let map: [(String, String)] = [
            ("山手線", "JY"), ("京浜東北", "JK"), ("根岸線", "JK"),
            ("中央線快速", "JC"), ("中央特快", "JC"), ("青梅線", "JC"), ("五日市線", "JC"),
            ("中央・総武", "JB"), ("総武線各駅", "JB"), ("総武本線", "JO"), ("総武快速", "JO"), ("横須賀線", "JO"),
            ("東海道本線", "CA"), ("東海道線", "JT"), ("上野東京", "JU"), ("宇都宮線", "JU"), ("高崎線", "JU"),
            ("湘南新宿", "JS"), ("埼京線", "JA"), ("川越線", "JA"),
            ("常磐線快速", "JJ"), ("常磐線各駅", "JL"), ("常磐線", "JJ"),
            ("京葉線", "JE"), ("武蔵野線", "JM"), ("南武線", "JN"), ("横浜線", "JH"), ("鶴見線", "JI"),
            ("御殿場線", "CB"), ("身延線", "CC"), ("飯田線", "CD"), ("武豊線", "CE"), ("中央本線", "CF"),
            ("銀座線", "G"), ("丸ノ内線", "M"), ("日比谷線", "H"), ("東西線", "T"), ("千代田線", "C"),
            ("有楽町線", "Y"), ("半蔵門線", "Z"), ("南北線", "N"), ("副都心線", "F"),
            ("浅草線", "A"), ("三田線", "I"), ("新宿線", "S"), ("大江戸線", "E"),
            ("京王井の頭", "IN"), ("京王線", "KO"), ("小田急", "OH"), ("東急東横", "TY"), ("田園都市", "DT"),
            ("新幹線", "新")
        ]
        for (key, sym) in map {
            if name.contains(key) { return sym }
        }
        let cleaned = name
            .replacingOccurrences(of: "ＪＲ", with: "")
            .replacingOccurrences(of: "JR", with: "")
            .replacingOccurrences(of: "東京メトロ", with: "")
            .replacingOccurrences(of: "都営", with: "")
        if cleaned.count >= 2 { return String(cleaned.prefix(2)) }
        return cleaned.isEmpty ? "JR" : cleaned
    }

    static func lineColor(forCode code: String, name: String) -> UIColor {
        let upper = code.uppercased()
        switch upper {
        case "JY": return UIColor(hex: 0x80C241) // Yamanote
        case "JK": return UIColor(hex: 0x00B2E5) // Keihin-Tohoku
        case "JC": return UIColor(hex: 0xF15A22) // Chuo Rapid
        case "JB": return UIColor(hex: 0xFFD400) // Chuo-Sobu Local
        case "JT": return UIColor(hex: 0xF68B1E) // Tokaido
        case "JO": return UIColor(hex: 0x0067C0) // Yokosuka / Sobu Rapid
        case "JS": return UIColor(hex: 0xE21F26) // Shonan-Shinjuku
        case "JA": return UIColor(hex: 0x00AC9A) // Saikyo
        case "JU": return UIColor(hex: 0xF68B1E) // Utsunomiya / Takasaki
        case "JJ": return UIColor(hex: 0x00B261) // Joban Rapid
        case "JL": return UIColor(hex: 0x9E9E9E) // Joban Local
        case "JE": return UIColor(hex: 0xC9242F) // Keiyo
        case "JM": return UIColor(hex: 0xF15A22) // Musashino
        case "JN": return UIColor(hex: 0xFFD400) // Nambu
        case "JH": return UIColor(hex: 0x80C241) // Yokohama
        case "JI": return UIColor(hex: 0xFFD400) // Tsurumi
        default:
            if name.contains("新幹線") { return UIColor(hex: 0x00833E) }
            if name.contains("特急") || name.contains("あずさ") || name.contains("ひたち") || name.contains("成田エクスプレス") {
                return UIColor(hex: 0xC9242F)
            }
            if name.contains("中央") { return UIColor(hex: 0xF15A22) }
            if name.contains("総武") || name.contains("房") { return UIColor(hex: 0x0075C2) }
            if name.contains("常磐") { return UIColor(hex: 0x0072BC) }
            if name.contains("京葉") { return UIColor(hex: 0xC9242F) }
            return jrGreen
        }
    }

    static func styleNavigationBar(_ navBar: UINavigationBar) {
        navBar.isTranslucent = false
        navBar.barTintColor = navBarBackground
        navBar.tintColor = .white
        navBar.barStyle = .black
        navBar.titleTextAttributes = [
            .foregroundColor: UIColor.white,
            .font: UIFont.boldSystemFont(ofSize: 17)
        ]
    }
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1.0) {
        let r = CGFloat((hex & 0xFF0000) >> 16) / 255.0
        let g = CGFloat((hex & 0x00FF00) >> 8) / 255.0
        let b = CGFloat(hex & 0x0000FF) / 255.0
        self.init(red: r, green: g, blue: b, alpha: alpha)
    }

    convenience init?(hexString: String) {
        let cleaned = hexString.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        guard cleaned.count == 6, let val = UInt32(cleaned, radix: 16) else { return nil }
        self.init(hex: val)
    }
}

final class ThemedNavigationController: UINavigationController {
    override func viewDidLoad() {
        super.viewDidLoad()
        Theme.styleNavigationBar(navigationBar)
        NotificationCenter.default.addObserver(self, selector: #selector(applyTheme), name: Theme.didChangeNotification, object: nil)
    }

    @objc private func applyTheme() {
        Theme.styleNavigationBar(navigationBar)
        setNeedsStatusBarAppearanceUpdate()
    }

    override var preferredStatusBarStyle: UIStatusBarStyle {
        return .lightContent
    }

    override var childForStatusBarStyle: UIViewController? {
        return nil
    }
}

enum VectorIcons {
    static func trainIcon(size: CGFloat = 24) -> UIImage {
        return render(size: size) { ctx, rect in
            let w = rect.width, h = rect.height
            let body = UIBezierPath(roundedRect: CGRect(x: w * 0.2, y: h * 0.1, width: w * 0.6, height: h * 0.66), cornerRadius: w * 0.14)
            body.lineWidth = 1.8
            body.stroke()

            let win = UIBezierPath(roundedRect: CGRect(x: w * 0.3, y: h * 0.2, width: w * 0.4, height: h * 0.22), cornerRadius: w * 0.04)
            win.lineWidth = 1.5
            win.stroke()

            ctx.fillEllipse(in: CGRect(x: w * 0.31, y: h * 0.54, width: w * 0.11, height: w * 0.11))
            ctx.fillEllipse(in: CGRect(x: w * 0.58, y: h * 0.54, width: w * 0.11, height: w * 0.11))

            ctx.setLineWidth(1.8)
            ctx.move(to: CGPoint(x: w * 0.32, y: h * 0.76))
            ctx.addLine(to: CGPoint(x: w * 0.2, y: h * 0.92))
            ctx.move(to: CGPoint(x: w * 0.68, y: h * 0.76))
            ctx.addLine(to: CGPoint(x: w * 0.8, y: h * 0.92))
            ctx.strokePath()
        }
    }

    static func routeIcon(size: CGFloat = 24) -> UIImage {
        // Authentic JR East 3 cascading vertical pill bars icon (matching Android bottom tab)
        return render(size: size) { _, rect in
            let w = rect.width, h = rect.height
            let barW = w * 0.19
            let r = barW / 2.0
            let b1 = UIBezierPath(roundedRect: CGRect(x: w * 0.14, y: h * 0.12, width: barW, height: h * 0.56), cornerRadius: r)
            let b2 = UIBezierPath(roundedRect: CGRect(x: w * 0.41, y: h * 0.24, width: barW, height: h * 0.56), cornerRadius: r)
            let b3 = UIBezierPath(roundedRect: CGRect(x: w * 0.68, y: h * 0.36, width: barW, height: h * 0.52), cornerRadius: r)
            b1.fill()
            b2.fill()
            b3.fill()
        }
    }

    static func stationIcon(size: CGFloat = 24) -> UIImage {
        // Authentic JR East station building roof + 2 arches icon
        return render(size: size) { _, rect in
            let w = rect.width, h = rect.height
            let building = UIBezierPath()
            building.move(to: CGPoint(x: w * 0.12, y: h * 0.40))
            building.addLine(to: CGPoint(x: w * 0.50, y: h * 0.14))
            building.addLine(to: CGPoint(x: w * 0.88, y: h * 0.40))
            building.addLine(to: CGPoint(x: w * 0.88, y: h * 0.86))
            building.addLine(to: CGPoint(x: w * 0.68, y: h * 0.86))
            building.addLine(to: CGPoint(x: w * 0.68, y: h * 0.62))
            building.addArc(withCenter: CGPoint(x: w * 0.60, y: h * 0.62), radius: w * 0.08, startAngle: 0, endAngle: .pi, clockwise: false)
            building.addLine(to: CGPoint(x: w * 0.52, y: h * 0.86))
            building.addLine(to: CGPoint(x: w * 0.48, y: h * 0.86))
            building.addLine(to: CGPoint(x: w * 0.48, y: h * 0.62))
            building.addArc(withCenter: CGPoint(x: w * 0.40, y: h * 0.62), radius: w * 0.08, startAngle: 0, endAngle: .pi, clockwise: false)
            building.addLine(to: CGPoint(x: w * 0.32, y: h * 0.86))
            building.addLine(to: CGPoint(x: w * 0.12, y: h * 0.86))
            building.close()
            building.fill()
        }
    }

    static func moreIcon(size: CGFloat = 24) -> UIImage {
        return render(size: size) { ctx, rect in
            let w = rect.width, h = rect.height
            let r = w * 0.09
            for cx in [w * 0.22, w * 0.5, w * 0.78] {
                ctx.fillEllipse(in: CGRect(x: cx - r, y: h * 0.5 - r, width: r * 2, height: r * 2))
            }
        }
    }

    static func starIcon(filled: Bool, size: CGFloat = 20) -> UIImage {
        return render(size: size) { _, rect in
            let center = CGPoint(x: rect.midX, y: rect.midY)
            let outerR = min(rect.width, rect.height) * 0.45
            let innerR = outerR * 0.44
            let path = UIBezierPath()
            for i in 0..<10 {
                let angle = CGFloat(i) * .pi / 5.0 - .pi / 2.0
                let radius = (i % 2 == 0) ? outerR : innerR
                let pt = CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
                if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
            }
            path.close()
            if filled {
                path.fill()
            } else {
                path.lineWidth = 1.5
                path.stroke()
            }
        }
    }

    private static func render(size: CGFloat, draw: (CGContext, CGRect) -> Void) -> UIImage {
        let rect = CGRect(x: 0, y: 0, width: size, height: size)
        UIGraphicsBeginImageContextWithOptions(rect.size, false, UIScreen.main.scale)
        if let ctx = UIGraphicsGetCurrentContext() {
            UIColor.black.setStroke()
            UIColor.black.setFill()
            draw(ctx, rect)
        }
        let img = UIGraphicsGetImageFromCurrentImageContext() ?? UIImage()
        UIGraphicsEndImageContext()
        return img.withRenderingMode(.alwaysTemplate)
    }
}
