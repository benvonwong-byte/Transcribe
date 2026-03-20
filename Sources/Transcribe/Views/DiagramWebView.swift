import SwiftUI
import WebKit

struct DiagramWebView: NSViewRepresentable {
    let diagramData: DiagramData?
    var onNodeTapped: ((String, String) -> Void)?

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        let handler = context.coordinator
        config.userContentController.add(handler, name: "nodeTapped")

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.setValue(false, forKey: "drawsBackground")

        if let htmlURL = Bundle.module.url(forResource: "diagram", withExtension: "html") {
            webView.loadFileURL(htmlURL, allowingReadAccessTo: htmlURL.deletingLastPathComponent())
        }

        context.coordinator.webView = webView
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        if let data = diagramData {
            context.coordinator.loadDiagram(data)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onNodeTapped: onNodeTapped)
    }

    class Coordinator: NSObject, WKScriptMessageHandler {
        var webView: WKWebView?
        var onNodeTapped: ((String, String) -> Void)?

        init(onNodeTapped: ((String, String) -> Void)?) {
            self.onNodeTapped = onNodeTapped
        }

        func loadDiagram(_ data: DiagramData) {
            guard let webView = webView else { return }
            guard let jsonData = try? JSONEncoder().encode(data),
                  let jsonString = String(data: jsonData, encoding: .utf8) else { return }

            let escaped = jsonString.replacingOccurrences(of: "'", with: "\\'")
            webView.evaluateJavaScript("window.loadDiagram('\(escaped)')")
        }

        func userContentController(_ userContentController: WKUserContentController,
                                    didReceive message: WKScriptMessage) {
            if message.name == "nodeTapped",
               let body = message.body as? [String: String],
               let label = body["label"],
               let summary = body["summary"] {
                DispatchQueue.main.async {
                    self.onNodeTapped?(label, summary)
                }
            }
        }
    }
}
