import UIKit
import WebKit
import UserNotifications

final class WebViewController: UIViewController, WKScriptMessageHandler, WKNavigationDelegate {
    private var webView: WKWebView!
    private var timer: Timer?
    private var bootstrapped = false
    private var triedOther = false

    private let bg = UIColor(red: 0.043, green: 0.059, blue: 0.102, alpha: 1)

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = bg
        let config = WKWebViewConfiguration()
        config.userContentController.add(self, name: "jiedan")
        webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = self
        webView.isOpaque = false
        webView.backgroundColor = bg
        webView.scrollView.backgroundColor = bg
        webView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(webView)
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: view.topAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
        KeepAlive.shared.startIfEnabled()
        bootstrapped = UserDefaults.standard.bool(forKey: "bootstrapped")
        loadPage()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.poll()
        }
    }

    deinit {
        timer?.invalidate()
    }

    private func loadPage() {
        let base = Api.base
        let tok = Api.token
        guard !base.isEmpty, let url = URL(string: base + "/m?token=" + tok) else { return }
        webView.load(URLRequest(url: url))
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        triedOther = false
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error) {
        tryOther()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        tryOther()
    }

    private func tryOther() {
        if triedOther { return }
        triedOther = true
        let ud = UserDefaults.standard
        let base = ud.string(forKey: "base") ?? ""
        let lan = ud.string(forKey: "lan") ?? ""
        let wan = ud.string(forKey: "wan") ?? ""
        let other = (base == lan) ? wan : lan
        if !other.isEmpty && other != base {
            ud.set(other, forKey: "base")
            loadPage()
        }
    }

    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any], let type = body["type"] as? String else { return }
        if type == "keepalive" {
            KeepAlive.shared.set((body["on"] as? Bool) ?? true)
        } else if type == "repair" {
            timer?.invalidate()
            timer = nil
            let ud = UserDefaults.standard
            ud.removeObject(forKey: "token")
            ud.removeObject(forKey: "base")
            if let app = UIApplication.shared.delegate as? AppDelegate {
                app.window?.rootViewController = UINavigationController(rootViewController: PairViewController())
            }
        }
    }

    private func poll() {
        guard !Api.base.isEmpty, !Api.token.isEmpty else { return }
        Api.request("/api/state", timeout: 3) { [weak self] obj in
            guard let self = self, let obj = obj, (obj["ok"] as? Bool) == true else { return }
            if let mob = obj["mobile"] as? [String: Any],
               let wan = mob["wan"] as? String, !wan.isEmpty {
                UserDefaults.standard.set(wan, forKey: "wan")
            }
            if let events = obj["events"] as? [[String: Any]] {
                self.handle(events: events)
            }
        }
    }

    private func handle(events: [[String: Any]]) {
        let ud = UserDefaults.standard
        var seen = Set(ud.stringArray(forKey: "notified") ?? [])
        let now = Date().timeIntervalSince1970
        var changed = false
        if !bootstrapped {
            for e in events {
                let st = (e["view_status"] as? String) ?? ""
                if st == "pending" || st == "queued" || st == "hit" {
                    seen.insert(keyOf(e))
                }
            }
            bootstrapped = true
            ud.set(true, forKey: "bootstrapped")
            ud.set(Array(seen.suffix(300)), forKey: "notified")
            return
        }
        for e in events {
            let st = (e["view_status"] as? String) ?? ""
            let k = keyOf(e)
            if seen.contains(k) { continue }
            let ts = (e["ts"] as? NSNumber)?.doubleValue ?? 0
            if st == "pending" && (now - ts) < 900 {
                seen.insert(k)
                changed = true
                notifyOrder(e)
            } else if st == "hit" {
                seen.insert(k)
                changed = true
                notifyHit(e)
            }
        }
        if changed {
            ud.set(Array(seen.suffix(300)), forKey: "notified")
        }
    }

    private func keyOf(_ e: [String: Any]) -> String {
        return ((e["source"] as? String) ?? "") + ":" + ((e["order_id"] as? String) ?? "")
    }

    private func sourceName(_ src: String) -> String {
        let names = ["wechat77": "77派单群", "wechat_nl": "NL派单群",
                     "qq77": "77电竞", "dd": "东东电竞"]
        return names[src] ?? src
    }

    private func notifyOrder(_ e: [String: Any]) {
        let src = (e["source"] as? String) ?? ""
        let oid = (e["order_id"] as? String) ?? ""
        let content = UNMutableNotificationContent()
        content.title = "新单 · " + sourceName(src)
        content.body = (e["demand"] as? String) ?? ""
        content.sound = .default
        content.categoryIdentifier = "ORDER"
        content.userInfo = ["source": src, "order_id": oid]
        let req = UNNotificationRequest(identifier: "o-" + src + "-" + oid,
                                        content: content, trigger: nil)
        UNUserNotificationCenter.current().add(req)
    }

    private func notifyHit(_ e: [String: Any]) {
        let content = UNMutableNotificationContent()
        content.title = "中单了"
        content.body = (e["demand"] as? String) ?? ""
        content.sound = .default
        content.categoryIdentifier = "HIT"
        let req = UNNotificationRequest(identifier: "h-" + keyOf(e),
                                        content: content, trigger: nil)
        UNUserNotificationCenter.current().add(req)
    }
}
