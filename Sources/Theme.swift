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

    // Route badge colors (Fast / Cheap / Easy)
    static let badgeFast = UIColor(hex: 0x1D9EBF)
    static let badgeCheap = UIColor(hex: 0xE19F37)
    static let badgeEasy = UIColor(hex: 0x58A573)

    // Semantic status colors
    static let statusNormal = UIColor(hex: 0x58A573)
    static let statusDelay = UIColor(hex: 0xE19F37)
    static let statusSuspend = UIColor(hex: 0xE3596E)
    static let statusInfo = UIColor(hex: 0x1D9EBF)

    // Dynamic palette
    static var background: UIColor { isDark ? UIColor(hex: 0x12191D) : UIColor(hex: 0xEFF2F5) }
    static var surface: UIColor { isDark ? UIColor(hex: 0x1B262C) : UIColor(hex: 0xFFFFFF) }
    static var surfaceSecondary: UIColor { isDark ? UIColor(hex: 0x24333B) : UIColor(hex: 0xF5F7FA) }
    static var navBarBackground: UIColor { isDark ? UIColor(hex: 0x162621) : jrGreen }
    static var tabBarBackground: UIColor { isDark ? UIColor(hex: 0x172126) : UIColor(hex: 0xFFFFFF) }
    static var textPrimary: UIColor { isDark ? UIColor(hex: 0xF2F6F8) : UIColor(hex: 0x1C252C) }
    static var textSecondary: UIColor { isDark ? UIColor(hex: 0x9BB0BC) : UIColor(hex: 0x5A6A75) }
    static var separator: UIColor { isDark ? UIColor(hex: 0x2D3E47) : UIColor(hex: 0xDCE2E8) }
    static var accent: UIColor { isDark ? UIColor(hex: 0x5EC286) : jrGreen }
    static var inputBackground: UIColor { isDark ? UIColor(hex: 0x24333B) : UIColor(hex: 0xF0F3F6) }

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
        return render(size: size) { ctx, rect in
            let w = rect.width, h = rect.height
            ctx.setLineWidth(1.8)
            ctx.strokeEllipse(in: CGRect(x: w * 0.14, y: h * 0.14, width: w * 0.24, height: w * 0.24))
            ctx.fillEllipse(in: CGRect(x: w * 0.62, y: h * 0.62, width: w * 0.24, height: w * 0.24))

            let path = UIBezierPath()
            path.lineWidth = 1.8
            path.move(to: CGPoint(x: w * 0.38, y: h * 0.26))
            path.addLine(to: CGPoint(x: w * 0.68, y: h * 0.26))
            path.addCurve(to: CGPoint(x: w * 0.32, y: h * 0.74),
                          controlPoint1: CGPoint(x: w * 0.9, y: h * 0.26),
                          controlPoint2: CGPoint(x: w * 0.1, y: h * 0.74))
            path.addLine(to: CGPoint(x: w * 0.62, y: h * 0.74))
            path.stroke()
        }
    }

    static func stationIcon(size: CGFloat = 24) -> UIImage {
        return render(size: size) { ctx, rect in
            let w = rect.width, h = rect.height
            let clock = UIBezierPath(ovalIn: CGRect(x: w * 0.12, y: h * 0.12, width: w * 0.76, height: h * 0.76))
            clock.lineWidth = 1.8
            clock.stroke()

            ctx.setLineWidth(1.8)
            ctx.setLineCap(.round)
            ctx.move(to: CGPoint(x: w * 0.5, y: h * 0.5))
            ctx.addLine(to: CGPoint(x: w * 0.5, y: h * 0.26))
            ctx.move(to: CGPoint(x: w * 0.5, y: h * 0.5))
            ctx.addLine(to: CGPoint(x: w * 0.68, y: h * 0.58))
            ctx.strokePath()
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
