import SwiftUI
import WebKit

struct BrowserSnifferView: View {
    @EnvironmentObject var coordinator: DownloadCoordinator
    @State private var address = "https://releases.ubuntu.com"
    @State private var desktopMode = false
    @State private var adBlockEnabled = true
    @State private var isLoading = false
    @State private var webCommand: WebCommand?
    @State private var sniffedLinks: [String] = []
    @State private var showSniffedSheet = false
    @State private var hlsVariants: [HLSDownloader.Variant] = []
    @State private var showVariantPicker = false

    private let hlsProbe = HLSDownloader()
    private let bookmarks = [
        ("Ubuntu", "https://releases.ubuntu.com"),
        ("Kernel", "https://kernel.org"),
        ("Archive", "https://archive.org")
    ]

    var body: some View {
        let theme = coordinator.selectedTheme
        NavigationStack {
            ZStack(alignment: .bottom) {
                VStack(spacing: 0) {
                    VStack(spacing: 8) {
                        HStack(spacing: 8) {
                            TextField("Enter URL...", text: $address)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .padding(8)
                                .background(theme.card)
                                .cornerRadius(10)
                            Button {
                                webCommand = .reload
                            } label: {
                                Image(systemName: "arrow.clockwise")
                                    .padding(8)
                                    .background(theme.card)
                                    .cornerRadius(10)
                            }
                            Button {
                                desktopMode.toggle()
                            } label: {
                                Image(systemName: desktopMode ? "desktopcomputer" : "iphone")
                                    .padding(8)
                                    .background(theme.card)
                                    .cornerRadius(10)
                            }
                            Button {
                                adBlockEnabled.toggle()
                            } label: {
                                Image(systemName: adBlockEnabled ? "shield.fill" : "shield")
                                    .padding(8)
                                    .background(theme.card)
                                    .foregroundColor(adBlockEnabled ? theme.accentGold : theme.muted)
                                    .cornerRadius(10)
                            }
                        }
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                Button { webCommand = .back } label: { Image(systemName: "chevron.left") }
                                    .padding(.horizontal, 8).padding(.vertical, 4).background(theme.card).cornerRadius(12)
                                Button { webCommand = .forward } label: { Image(systemName: "chevron.right") }
                                    .padding(.horizontal, 8).padding(.vertical, 4).background(theme.card).cornerRadius(12)
                                ForEach(bookmarks, id: \.0) { label, url in
                                    Button(label) {
                                        address = url
                                        webCommand = .load(url)
                                    }
                                    .font(.caption)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(theme.card)
                                    .cornerRadius(12)
                                }
                            }
                        }
                    }
                    .padding()
                    .background(theme.background)

                    if isLoading {
                        ProgressView()
                            .progressViewStyle(.linear)
                            .tint(theme.accentGold)
                    }

                    WebSnifferRepresentable(urlString: address, desktopMode: desktopMode, adBlockEnabled: adBlockEnabled, command: $webCommand, isLoading: $isLoading) { capturedURL in
                        if !sniffedLinks.contains(capturedURL) {
                            sniffedLinks.insert(capturedURL, at: 0)
                        }
                    }
                }

                if !sniffedLinks.isEmpty {
                    Button {
                        showSniffedSheet = true
                    } label: {
                        HStack(spacing: 8) {
                            Circle().fill(theme.accentGold).frame(width: 8, height: 8)
                            Text("\(sniffedLinks.count) Sniffed Streams")
                                .font(.caption.bold())
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(.ultraThinMaterial)
                        .cornerRadius(24)
                        .overlay(RoundedRectangle(cornerRadius: 24).stroke(theme.accentGold, lineWidth: 1))
                        .padding(.bottom, 14)
                    }
                }
            }
            .navigationTitle("Browser Sniffer")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showSniffedSheet) {
                NavigationStack {
                    List(sniffedLinks, id: \.self) { link in
                        HStack {
                            Text(URL(string: link)?.lastPathComponent ?? link)
                                .font(.caption)
                                .lineLimit(1)
                            Spacer()
                            Button("Pour") {
                                handleSniffedSelection(link)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(theme.crimson)
                        }
                    }
                    .navigationTitle("Detected Resources")
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Done") { showSniffedSheet = false }
                        }
                    }
                }
            }
            .sheet(isPresented: $showVariantPicker) {
                NavigationStack {
                    List(hlsVariants) { variant in
                        Button {
                            coordinator.enqueue(urlString: variant.url.absoluteString)
                            showVariantPicker = false
                        } label: {
                            HStack {
                                Text(variant.resolution).font(.headline)
                                Spacer()
                                Text("\(variant.bandwidth / 1000) kbps")
                                    .font(.caption.monospaced())
                                    .foregroundColor(theme.muted)
                            }
                        }
                    }
                    .navigationTitle("Select Stream Quality")
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Cancel") { showVariantPicker = false }
                        }
                    }
                }
            }
        }
    }

    private func handleSniffedSelection(_ link: String) {
        if link.lowercased().contains(".m3u8"), let url = URL(string: link) {
            Task {
                if let text = try? await hlsProbe.fetchPlaylistText(url: url) {
                    let variants = await hlsProbe.parseVariants(from: text, baseURL: url)
                    if !variants.isEmpty {
                        await MainActor.run {
                            self.hlsVariants = variants
                            self.showSniffedSheet = false
                            self.showVariantPicker = true
                        }
                        return
                    }
                }
                await MainActor.run {
                    coordinator.enqueue(urlString: link)
                    showSniffedSheet = false
                }
            }
        } else {
            coordinator.enqueue(urlString: link)
            showSniffedSheet = false
        }
    }
}

private enum WebCommand: Equatable {
    case back, forward, reload, load(String)
}

private struct WebSnifferRepresentable: UIViewRepresentable {
    let urlString: String
    let desktopMode: Bool
    let adBlockEnabled: Bool
    @Binding var command: WebCommand?
    @Binding var isLoading: Bool
    let onCapturedLink: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onCapturedLink: onCapturedLink, isLoading: $isLoading) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        let scriptSource = """
        (function() {
            const extRe = /\\.(m3u8|mp4|mkv|webm|zip|rar|7z|iso|torrent)(\\?|$)/i;
            const notify = (u) => {
                if (u && (u.startsWith('magnet:') || extRe.test(u))) {
                    window.webkit.messageHandlers.sniffer.postMessage(u);
                }
            };
            const origFetch = window.fetch;
            window.fetch = function() {
                try { notify(typeof arguments[0] === 'string' ? arguments[0] : arguments[0]?.url); } catch(e) {}
                return origFetch.apply(this, arguments);
            };
            const scanDOM = () => {
                document.querySelectorAll('video, source, a').forEach(el => notify(el.src || el.href));
            };
            new MutationObserver(scanDOM).observe(document.documentElement, { childList: true, subtree: true });
            window.addEventListener('load', scanDOM);
        })();
        """
        config.userContentController.addUserScript(WKUserScript(source: scriptSource, injectionTime: .atDocumentStart, forMainFrameOnly: false))
        config.userContentController.add(context.coordinator, name: "sniffer")

        if adBlockEnabled {
            let blockRules = """
            [{"trigger":{"url-filter":".*(doubleclick|googlesyndication|adservice|popads).*"},"action":{"type":"block"}}]
            """
            WKContentRuleListStore.default().compileContentRuleList(forIdentifier: "AquaPullAdBlock", encodedContentRuleList: blockRules) { list, _ in
                if let list {
                    config.userContentController.add(list)
                }
            }
        }

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        if desktopMode {
            webView.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 14_0) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15"
        }
        if let url = URL(string: urlString) {
            webView.load(URLRequest(url: url))
        }
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        uiView.customUserAgent = desktopMode
            ? "Mozilla/5.0 (Macintosh; Intel Mac OS X 14_0) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15"
            : nil
        if let cmd = command {
            DispatchQueue.main.async {
                switch cmd {
                case .back: if uiView.canGoBack { uiView.goBack() }
                case .forward: if uiView.canGoForward { uiView.goForward() }
                case .reload: uiView.reload()
                case .load(let u): if let url = URL(string: u) { uiView.load(URLRequest(url: url)) }
                }
                self.command = nil
            }
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        let onCapturedLink: (String) -> Void
        @Binding var isLoading: Bool
        init(onCapturedLink: @escaping (String) -> Void, isLoading: Binding<Bool>) {
            self.onCapturedLink = onCapturedLink
            self._isLoading = isLoading
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            isLoading = true
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            isLoading = false
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            if let url = message.body as? String {
                DispatchQueue.main.async { self.onCapturedLink(url) }
            }
        }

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
