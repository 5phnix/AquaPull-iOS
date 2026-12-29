import SwiftUI
import WebKit

struct BrowserSnifferView: View {
    @EnvironmentObject var coordinator: DownloadCoordinator
    @State private var address = "https://releases.ubuntu.com"

    var body: some View {
        let theme = coordinator.selectedTheme
        NavigationStack {
            VStack(spacing: 0) {
                HStack {
                    TextField("Enter URL...", text: $address)
                        .textInputAutocapitalization(.never)
                        .padding(8)
                        .background(theme.card)
                        .cornerRadius(10)
                    Button("Go") {}
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(theme.crimson)
                        .foregroundColor(.white)
                        .cornerRadius(10)
                }
                .padding()
                .background(theme.background)

                WebSnifferRepresentable(urlString: address) { capturedURL in
                    coordinator.enqueue(urlString: capturedURL)
                }
            }
            .navigationTitle("Browser Sniffer")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

private struct WebSnifferRepresentable: UIViewRepresentable {
    let urlString: String
    let onCapturedLink: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onCapturedLink: onCapturedLink) }

    func makeUIView(context: Context) -> WKWebView {
        let webView = WKWebView()
        webView.navigationDelegate = context.coordinator
        if let url = URL(string: urlString) {
            webView.load(URLRequest(url: url))
        }
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate {
        let onCapturedLink: (String) -> Void
        init(onCapturedLink: @escaping (String) -> Void) { self.onCapturedLink = onCapturedLink }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            if let url = navigationAction.request.url?.absoluteString,
               url.hasPrefix("magnet:") || url.hasSuffix(".torrent") || url.hasSuffix(".zip") || url.hasSuffix(".iso") {
                onCapturedLink(url)
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }
    }
}
