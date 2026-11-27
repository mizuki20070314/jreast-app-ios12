import UIKit
import WebKit

final class WebViewerViewController: UIViewController, WKNavigationDelegate {
    private let initialURL: URL
    private let pageTitle: String
    private var webView: WKWebView!
    private let progressView = UIProgressView(progressViewStyle: .bar)
    private var backButton: UIBarButtonItem!
    private var forwardButton: UIBarButtonItem!
    private var progressObservation: NSKeyValueObservation?

    init(url: URL, title: String) {
        self.initialURL = url
        self.pageTitle = title
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        progressObservation?.invalidate()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = pageTitle
        view.backgroundColor = Theme.background

        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = self
        webView.customUserAgent = HTMLHelper.mobileUserAgent
        webView.translatesAutoresizingMaskIntoConstraints = false

        progressView.translatesAutoresizingMaskIntoConstraints = false
        progressView.progressTintColor = Theme.jrAccentGreen
        progressView.trackTintColor = .clear

        view.addSubview(webView)
        view.addSubview(progressView)

        NSLayoutConstraint.activate([
            progressView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            progressView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            progressView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            progressView.heightAnchor.constraint(equalToConstant: 2),

            webView.topAnchor.constraint(equalTo: progressView.bottomAnchor),
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        backButton = UIBarButtonItem(title: "◀", style: .plain, target: self, action: #selector(goBack))
        forwardButton = UIBarButtonItem(title: "▶", style: .plain, target: self, action: #selector(goForward))
        let reloadBtn = UIBarButtonItem(barButtonSystemItem: .refresh, target: self, action: #selector(reloadPage))
        let safariBtn = UIBarButtonItem(title: "Safari", style: .plain, target: self, action: #selector(openInSafari))
        navigationItem.rightBarButtonItems = [safariBtn, reloadBtn, forwardButton, backButton]
        updateNavButtons()

        progressObservation = webView.observe(\.estimatedProgress, options: [.new]) { [weak self] wv, _ in
            guard let self = self else { return }
            let p = Float(wv.estimatedProgress)
            self.progressView.setProgress(p, animated: true)
            self.progressView.isHidden = p >= 1.0
        }

        webView.load(URLRequest(url: initialURL))
    }

    @objc private func goBack() { if webView.canGoBack { webView.goBack() } }
    @objc private func goForward() { if webView.canGoForward { webView.goForward() } }
    @objc private func reloadPage() { webView.reload() }

    @objc private func openInSafari() {
        let target = webView.url ?? initialURL
        UIApplication.shared.open(target, options: [:], completionHandler: nil)
    }

    private func updateNavButtons() {
        backButton.isEnabled = webView.canGoBack
        forwardButton.isEnabled = webView.canGoForward
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        updateNavButtons()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        updateNavButtons()
    }
}
