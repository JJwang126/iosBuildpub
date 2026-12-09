import UIKit
import WebKit
import Network

final class BrowserViewController: UIViewController, WKNavigationDelegate, WKUIDelegate {
    private let server: GameServer
    private var webView: WKWebView!
    private let progress = UIProgressView(progressViewStyle: .bar)
    private var progressObservation: NSKeyValueObservation?
    private var lastRequest: URLRequest
    private var dnsProxy: LocalDNSProxy?
    private var triedFallback = false
    private var assistant: SpeedAssistantView!
    private var gameSpeed = UserDefaults.standard.integer(forKey: "game_speed")
    private var speedEnabled = UserDefaults.standard.bool(forKey: "speed_enabled")
    private let scriptHandler = GameScriptHandler()
    private let speedTemplate = Bundle.main.url(forResource: "game-speed", withExtension: "js")
        .flatMap { try? String(contentsOf: $0, encoding: .utf8) }
    private let loaderScript = Bundle.main.url(forResource: "script-loader", withExtension: "js")
        .flatMap { try? String(contentsOf: $0, encoding: .utf8) }

    init(server: GameServer) {
        self.server = server
        self.lastRequest = URLRequest(url: server.url)
        super.init(nibName: nil, bundle: nil)
        if !GameSpeedAdapter.speeds.contains(gameSpeed) { gameSpeed = 1 }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "PokeCatch · \(server.title)"
        view.backgroundColor = GameStyle.background
        navigationItem.leftBarButtonItem = UIBarButtonItem(
            image: UIImage(systemName: "chevron.left"), style: .plain,
            target: self, action: #selector(goBack))
        navigationItem.leftBarButtonItem?.accessibilityLabel = "返回上一页或选服主界面"
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .refresh, target: self, action: #selector(reload))

        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.allowsInlineMediaPlayback = true
        if server.supportsSpeed {
            configuration.setURLSchemeHandler(scriptHandler, forURLScheme: "pokecatch-script")
        }
        webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.translatesAutoresizingMaskIntoConstraints = false
        progress.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(webView)
        view.addSubview(progress)
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            webView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            webView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            progress.topAnchor.constraint(equalTo: webView.topAnchor),
            progress.leadingAnchor.constraint(equalTo: webView.leadingAnchor),
            progress.trailingAnchor.constraint(equalTo: webView.trailingAnchor)
        ])
        progressObservation = webView.observe(\.estimatedProgress, options: [.new]) { [weak self] webView, _ in
            self?.progress.progress = Float(webView.estimatedProgress)
            self?.progress.isHidden = webView.estimatedProgress >= 1
        }
        installSpeedScripts()
        assistant = SpeedAssistantView(server: server, speed: gameSpeed, enabled: speedEnabled)
        assistant.translatesAutoresizingMaskIntoConstraints = false
        assistant.onHome = { [weak self] in self?.returnHome() }
        assistant.onOpen = { [weak self] in self?.applyGameSpeed() }
        assistant.onChange = { [weak self] speed, enabled in
            guard let self else { return }
            self.gameSpeed = speed
            self.speedEnabled = enabled
            UserDefaults.standard.set(speed, forKey: "game_speed")
            UserDefaults.standard.set(enabled, forKey: "speed_enabled")
            self.installSpeedScripts()
            self.applyGameSpeed()
        }
        view.addSubview(assistant)
        NSLayoutConstraint.activate([
            assistant.topAnchor.constraint(equalTo: webView.topAnchor),
            assistant.bottomAnchor.constraint(equalTo: webView.bottomAnchor),
            assistant.leadingAnchor.constraint(equalTo: webView.leadingAnchor),
            assistant.trailingAnchor.constraint(equalTo: webView.trailingAnchor)
        ])
        webView.load(lastRequest)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    @objc private func goBack() {
        if webView.canGoBack { webView.goBack() }
        else { returnHome() }
    }

    @objc private func reload() {
        assistant.update(ready: false)
        webView.load(lastRequest)
    }

    private func returnHome() {
        webView.stopLoading()
        navigationController?.popToRootViewController(animated: true)
    }

    private func configuredSpeedScript() -> String? {
        speedTemplate?.replacingOccurrences(of: "__POKECATCH_INITIAL_SPEED__", with: String(gameSpeed))
            .replacingOccurrences(of: "__POKECATCH_ENABLED__", with: speedEnabled ? "true" : "false")
    }

    private func installSpeedScripts() {
        let controller = webView.configuration.userContentController
        controller.removeAllUserScripts()
        guard server.supportsSpeed, let loaderScript, let script = configuredSpeedScript() else { return }
        for source in [loaderScript, script] {
            controller.addUserScript(WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
    }

    private func applyGameSpeed() {
        guard server.supportsSpeed, let script = configuredSpeedScript() else { return }
        webView.evaluateJavaScript(script) { [weak self] result, error in
            self?.assistant.update(ready: error == nil && (result as? Bool) == true)
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { applyGameSpeed() }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let scheme = navigationAction.request.url?.scheme?.lowercased(),
              scheme == "https" || scheme == "http" else { decisionHandler(.cancel); return }
        if navigationAction.targetFrame?.isMainFrame == true { lastRequest = navigationAction.request }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error) { handle(error) }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!,
                 withError error: Error) { handle(error) }

    private func handle(_ error: Error) {
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled { return }
        if nsError.domain == NSURLErrorDomain,
           [NSURLErrorCannotFindHost, NSURLErrorDNSLookupFailed].contains(nsError.code),
           !triedFallback {
            triedFallback = true
            let proxy = LocalDNSProxy()
            dnsProxy = proxy
            progress.isHidden = false
            proxy.start { [weak self] result in
                DispatchQueue.main.async {
                    guard let self else { proxy.stop(); return }
                    switch result {
                    case .success(let port):
                        let endpoint = NWEndpoint.hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: port)!)
                        self.webView.configuration.websiteDataStore.proxyConfigurations = [
                            ProxyConfiguration(httpCONNECTProxy: endpoint)
                        ]
                        self.webView.load(self.lastRequest)
                    case .failure(let error): self.showError(error)
                    }
                }
            }
            return
        }
        showError(error)
    }

    private func showError(_ error: Error) {
        guard presentedViewController == nil else { return }
        progress.isHidden = true
        let detail = error as NSError
        let alert = UIAlertController(title: "网页加载失败",
            message: "\(detail.localizedDescription)\n错误：\(detail.domain) / \(detail.code)",
            preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "重试", style: .default) { [weak self] _ in self?.reload() })
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        present(alert, animated: true)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { webView.reload() }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil { webView.load(navigationAction.request) }
        return nil
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let alert = UIAlertController(title: "网页提示", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "确定", style: .default) { _ in completionHandler() })
        present(alert, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let alert = UIAlertController(title: "网页确认", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "确定", style: .default) { _ in completionHandler(true) })
        alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in completionHandler(false) })
        present(alert, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String,
                 defaultText: String?, initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (String?) -> Void) {
        let alert = UIAlertController(title: "网页输入", message: prompt, preferredStyle: .alert)
        alert.addTextField { $0.text = defaultText }
        alert.addAction(UIAlertAction(title: "确定", style: .default) { _ in
            completionHandler(alert.textFields?.first?.text)
        })
        alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in completionHandler(nil) })
        present(alert, animated: true)
    }

    deinit {
        webView?.configuration.websiteDataStore.proxyConfigurations = []
        dnsProxy?.stop()
    }
}
