import Foundation
import WebKit

/// Podaje stronie pliki z folderu www. Do index.html wkłada zapisane dane i lokalną czcionkę.
final class LocalFiles: NSObject, WKURLSchemeHandler {
    var pendingPause: String?
    private static let font = "https://fonts.googleapis.com/css2?family=Archivo:wdth,wght@100..125,400..800&display=swap"
    private static let types = ["html": "text/html", "js": "text/javascript", "json": "application/json",
                                "css": "text/css", "woff2": "font/woff2", "txt": "text/plain"]

    func webView(_ webView: WKWebView, start task: any WKURLSchemeTask) {
        guard let url = task.request.url,
              let root = Bundle.main.resourceURL?.appendingPathComponent("www", isDirectory: true).standardizedFileURL else {
            task.didFailWithError(URLError(.badURL)); return
        }
        let file = root.appendingPathComponent(url.path).standardizedFileURL
        guard file.path.hasPrefix(root.path + "/"), var data = try? Data(contentsOf: file, options: .mappedIfSafe) else {
            task.didFailWithError(URLError(.fileDoesNotExist)); return
        }
        if file.lastPathComponent == "index.html" { data = prepared(data) }
        let type = Self.types[file.pathExtension] ?? "application/octet-stream"
        let headers = ["Content-Type": type.hasPrefix("text/") ? type + "; charset=utf-8" : type,
                       "Content-Length": String(data.count), "Cache-Control": "no-store"]
        guard let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: headers) else {
            task.didFailWithError(URLError(.badServerResponse)); return
        }
        task.didReceive(response)
        task.didReceive(data)
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: any WKURLSchemeTask) {}

    private func prepared(_ data: Data) -> Data {
        var start: [String: Any] = ["data": Store.read() ?? NSNull()]
        if let pause = pendingPause { start["pause"] = pause; pendingPause = nil }
        guard var html = String(data: data, encoding: .utf8),
              let json = try? JSONSerialization.data(withJSONObject: start),
              let text = String(data: json, encoding: .utf8) else { return data }
        // Znak < nie może zamknąć znacznika script, więc zapisujemy go jako \u003c.
        let safe = text.replacingOccurrences(of: "<", with: "\\u003c")
        html = html.replacingOccurrences(of: Self.font, with: "fonts/archivo.css")
        if let head = html.range(of: "<meta charset=\"utf-8\">") {
            html.insert(contentsOf: "<script>window.tropikNative=\(safe)</script>", at: head.upperBound)
        }
        return Data(html.utf8)
    }
}
