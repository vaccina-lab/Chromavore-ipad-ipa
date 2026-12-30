import SwiftUI
import WebKit

struct ContentView: View {
    var body: some View {
        WebContainer().ignoresSafeArea()
    }
}

struct WebContainer: UIViewRepresentable {
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.allowsInlineMediaPlayback = true
        cfg.mediaTypesRequiringUserActionForPlayback = []
        cfg.preferences.javaScriptCanOpenWindowsAutomatically = true
        let wv = WKWebView(frame: .zero, configuration: cfg)
        wv.scrollView.isScrollEnabled = false
        wv.scrollView.bounces = false
        wv.scrollView.contentInsetAdjustmentBehavior = .never
        wv.isOpaque = false
        wv.backgroundColor = UIColor(red: 0.04, green: 0.02, blue: 0.07, alpha: 1)
        wv.navigationDelegate = context.coordinator
        context.coordinator.startAndLoad(wv)
        return wv
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate {
        private let server: LocalServer
        override init() {
            let root = (Bundle.main.resourceURL ?? Bundle.main.bundleURL).appendingPathComponent("www")
            server = LocalServer(root: root)
            super.init()
        }
        func startAndLoad(_ wv: WKWebView) {
            do { try server.start() } catch { loadFallback(wv); return }
            waitForPort(wv, tries: 0)
        }
        private func waitForPort(_ wv: WKWebView, tries: Int) {
            if server.port != 0 {
                // localhost is a secure context, so getUserMedia (camera/mic) works from the bundled app.
                if let url = URL(string: "http://127.0.0.1:\(server.port)/index.html") {
                    wv.load(URLRequest(url: url))
                    return
                }
            }
            if tries < 120 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { self.waitForPort(wv, tries: tries + 1) }
            } else { loadFallback(wv) }
        }
        private func loadFallback(_ wv: WKWebView) {
            if let u = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "www") {
                wv.loadFileURL(u, allowingReadAccessTo: u.deletingLastPathComponent())
            }
        }
        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            decisionHandler(.allow)
        }
    }
}
