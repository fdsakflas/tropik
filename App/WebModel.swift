import SwiftUI
import UIKit
import WebKit

/// Trzyma jedną stronę (folder www) i odpowiada na jej polecenia.
@MainActor
final class WebModel: NSObject, ObservableObject {
    static let scheme = "tropik-www"
    let view: WKWebView
    /// Wybrana karta i widoczność dolnego paska; ustawia je strona poleceniem nav.
    @Published private(set) var tab = "dzis"
    @Published private(set) var showsBar = false
    private let files: LocalFiles
    private var ready = false

    override init() {
        let files = LocalFiles()
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(files, forURLScheme: Self.scheme)
        config.mediaTypesRequiringUserActionForPlayback = []
        self.files = files
        self.view = WKWebView(frame: .zero, configuration: config)
        super.init()
        config.userContentController.addScriptMessageHandler(self, contentWorld: .page, name: "tropik")
        // Konfiguracja jest kopiowana przy tworzeniu widoku, dlatego dodajemy obsługę także do jego kopii.
        if view.configuration.userContentController !== config.userContentController {
            view.configuration.userContentController.addScriptMessageHandler(self, contentWorld: .page, name: "tropik")
        }
        view.navigationDelegate = self
        view.isOpaque = false
        view.backgroundColor = .clear
        view.scrollView.backgroundColor = .clear
        view.scrollView.bounces = false
        view.scrollView.contentInsetAdjustmentBehavior = .never
        NotificationCenter.default.addObserver(forName: Band.changed, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.view.evaluateJavaScript("window.tropikOpaska && window.tropikOpaska()", completionHandler: nil)
            }
        }
        load()
    }

    private func load() {
        ready = false
        if let url = URL(string: "\(Self.scheme)://app/index.html") {
            view.load(URLRequest(url: url))
        }
    }

    /// tropik://pauza?app=tiktok, otwierane przez automatyzację w Skrótach.
    func open(_ url: URL) {
        guard url.scheme == "tropik", url.host == "pauza",
              let name = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "app" })?.value,
              let app = Pause.App(rawValue: name) else { return }
        if ready {
            view.evaluateJavaScript("window.tropikPauza && window.tropikPauza('\(app.rawValue)')", completionHandler: nil)
        } else {
            files.pendingPause = app.rawValue
        }
    }

    func select(_ id: String) {
        view.evaluateJavaScript("window.tropikGo && window.tropikGo('\(id)')", completionHandler: nil)
    }

    private func answer(_ cmd: String, _ body: [String: Any]) async -> Any? {
        switch cmd {
        case "save":
            guard let json = body["json"] as? String else { return false }
            return Store.write(json)
        case "nav":
            withAnimation(.snappy(duration: 0.25)) {
                tab = body["tab"] as? String ?? tab
                showsBar = body["show"] as? Bool ?? false
            }
            return true
        case "status":
            return await Status.current()
        case "askSteps":
            _ = await Steps.lastWeek()
            return await Status.current()
        case "steps":
            return await Steps.lastWeek()
        case "band":
            return Band.read()
        case "bandClear":
            Band.clear()
            return true
        case "shortcuts":
            // Sama aplikacja Skróty albo gotowy skrót „Opaska”, po którym iOS wraca do Progress.
            let run = "shortcuts://x-callback-url/run-shortcut?name=Opaska&x-success=tropik%3A%2F%2Fopaska"
            guard let url = URL(string: body["run"] as? Bool == true ? run : "shortcuts://") else { return false }
            return await UIApplication.shared.open(url)
        case "askNotif":
            await Reminders.ask()
            return await Status.current()
        case "askAlarm":
            await Alarms.ask()
            return await Status.current()
        case "plan":
            await Reminders.replace(with: body["list"] as? [[String: Any]] ?? [])
            await Alarms.set(body["alarm"] as? [String: Any])
            return await Status.current()
        case "timer":
            await Reminders.timer(body)
            return true
        case "copy":
            UIPasteboard.general.string = body["text"] as? String
            return true
        case "awake":
            UIApplication.shared.isIdleTimerDisabled = body["on"] as? Bool ?? false
            return true
        case "pass":
            guard let name = body["app"] as? String, let app = Pause.App(rawValue: name) else { return false }
            Pause.allow(minutes: body["min"] as? Int ?? 10)
            return await UIApplication.shared.open(app.url)
        case "settings":
            guard let url = URL(string: UIApplication.openSettingsURLString) else { return false }
            return await UIApplication.shared.open(url)
        default:
            return nil
        }
    }
}

extension WebModel: WKScriptMessageHandlerWithReply {
    func userContentController(_ controller: WKUserContentController,
                               didReceive message: WKScriptMessage) async -> (Any?, String?) {
        guard message.frameInfo.isMainFrame,
              message.frameInfo.securityOrigin.protocol == Self.scheme,
              let body = message.body as? [String: Any],
              let cmd = body["cmd"] as? String else { return (nil, "Nieznane polecenie") }
        return (await answer(cmd, body) ?? NSNull(), nil)
    }
}

extension WebModel: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { ready = true }

    // iOS potrafi zamknąć proces strony w tle. Dane są w pliku, więc wystarczy wczytać ją ponownie.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { load() }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let url = action.request.url else { return .cancel }
        if url.scheme == Self.scheme || url.scheme == "about" { return .allow }
        if url.scheme == "https" { _ = await UIApplication.shared.open(url) }
        return .cancel
    }
}

struct WebScreen: UIViewRepresentable {
    let model: WebModel
    func makeUIView(context: Context) -> WKWebView { model.view }
    func updateUIView(_ view: WKWebView, context: Context) {}
}
