import SwiftUI
import WebKit
import UIKit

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
        let ucc = cfg.userContentController
        ucc.add(context.coordinator, name: "bridge")
        ucc.addUserScript(WKUserScript(source: Self.shareShim, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        let wv = WKWebView(frame: .zero, configuration: cfg)
        wv.scrollView.isScrollEnabled = false
        wv.scrollView.bounces = false
        wv.scrollView.contentInsetAdjustmentBehavior = .never
        wv.isOpaque = false
        wv.backgroundColor = UIColor(red: 0.04, green: 0.02, blue: 0.07, alpha: 1)
        wv.navigationDelegate = context.coordinator
        context.coordinator.webView = wv
        context.coordinator.startAndLoad(wv)
        return wv
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "bridge")
    }

    // WKWebView has no web share sheet or downloads; expose navigator.share/canShare backed by a
    // native UIActivityViewController so exports can be saved to Photos / Files / shared.
    static let shareShim = """
    (function(){
      function post(m){ try{ window.webkit.messageHandlers.bridge.postMessage(m); }catch(e){} }
      if(!navigator.canShare){ navigator.canShare=function(d){ return !!(d&&d.files&&d.files.length); }; }
      if(!navigator.share){ navigator.share=function(d){ return new Promise(function(res,rej){
        if(!d||!d.files||!d.files.length){ rej(new Error('no files')); return; }
        var f=d.files[0], r=new FileReader();
        r.onload=function(){ post({type:'share', name:(f.name||'chromavore'), dataURL:r.result}); res(); };
        r.onerror=function(){ rej(new Error('read failed')); };
        r.readAsDataURL(f);
      }); }; }
    })();
    """

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        private let server: LocalServer
        weak var webView: WKWebView?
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
        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "bridge",
                  let body = message.body as? [String: Any],
                  body["type"] as? String == "share",
                  let name = body["name"] as? String,
                  let dataURL = body["dataURL"] as? String,
                  let comma = dataURL.firstIndex(of: ","),
                  let data = Data(base64Encoded: String(dataURL[dataURL.index(after: comma)...])) else { return }
            let safe = name.replacingOccurrences(of: "/", with: "_")
            let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(safe)
            do { try data.write(to: tmp) } catch { return }
            DispatchQueue.main.async { [weak self] in
                let av = UIActivityViewController(activityItems: [tmp], applicationActivities: nil)
                if let pop = av.popoverPresentationController, let wv = self?.webView {
                    pop.sourceView = wv
                    pop.sourceRect = wv.bounds
                }
                guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                      let root = scene.windows.first?.rootViewController else { return }
                var top = root
                while let p = top.presentedViewController { top = p }
                top.present(av, animated: true)
            }
        }
    }
}
