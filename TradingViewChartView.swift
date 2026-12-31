import SwiftUI
import WebKit

/// چارتی فەرمیی TradingView (Advanced Chart widget) — داتای ڕاستەوخۆ، بێ API Key
struct TradingViewWidgetView: UIViewRepresentable {
    let symbol: String
    let timeframe: Timeframe

    func makeUIView(context: Context) -> WKWebView {
        let web = WKWebView()
        web.isOpaque = false
        web.backgroundColor = .black
        web.scrollView.backgroundColor = .black
        web.scrollView.isScrollEnabled = false
        web.navigationDelegate = context.coordinator
        web.uiDelegate = context.coordinator
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {
        let page = html
        // تەنها کاتێک symbol یان timeframe گۆڕا دووبارە بار دەکرێت
        guard page != context.coordinator.loadedPage else { return }
        context.coordinator.loadedPage = page
        web.loadHTMLString(page, baseURL: URL(string: "https://localhost"))
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    private var tvSymbol: String {
        let clean = symbol.uppercased().filter { $0.isLetter || $0.isNumber || $0 == ":" }
        if clean.contains(":") { return clean }
        // جووتە دراو و کانزاکان لە OANDA
        return symbol.contains("/") ? "OANDA:\(clean)" : clean
    }

    private var tvInterval: String {
        switch timeframe {
        case .m1: return "1"
        case .m5: return "5"
        case .m15: return "15"
        case .m30: return "30"
        case .h1: return "60"
        case .h4: return "240"
        case .d1: return "D"
        case .w1: return "W"
        }
    }

    private var html: String {
        """
        <!DOCTYPE html>
        <html>
        <head>
        <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1">
        <style>
          html, body, .tradingview-widget-container { margin: 0; padding: 0; width: 100%; height: 100%; background: #000; }
        </style>
        </head>
        <body>
        <div class="tradingview-widget-container">
          <div class="tradingview-widget-container__widget" style="width:100%;height:calc(100% - 24px)"></div>
          <div style="height:24px;font:11px -apple-system;text-align:center">
            <a href="https://www.tradingview.com/" style="color:#9CA3AF">Chart by TradingView</a>
          </div>
          <script type="text/javascript" src="https://s3.tradingview.com/external-embedding/embed-widget-advanced-chart.js" async>
          {
            "autosize": true,
            "symbol": "\(tvSymbol)",
            "interval": "\(tvInterval)",
            "timezone": "\(TimeZone.current.identifier)",
            "theme": "dark",
            "style": "1",
            "locale": "en",
            "backgroundColor": "rgba(0, 0, 0, 1)",
            "hide_side_toolbar": false,
            "hide_volume": true,
            "withdateranges": true,
            "studies": ["RSI@tv-basicstudies"],
            "allow_symbol_change": false,
            "save_image": false,
            "support_host": "https://www.tradingview.com"
          }
          </script>
        </div>
        </body>
        </html>
        """
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        var loadedPage = ""

        // بەستەرەکان لە Safari دەکرێنەوە
        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
            if navigationAction.navigationType == .linkActivated, let url = navigationAction.request.url {
                _ = await UIApplication.shared.open(url)
                return .cancel
            }
            return .allow
        }

        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                     for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let url = navigationAction.request.url {
                UIApplication.shared.open(url)
            }
            return nil
        }
    }
}
