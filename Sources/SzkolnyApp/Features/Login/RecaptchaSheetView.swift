// szkolny-ios/Sources/SzkolnyApp/Features/Login/RecaptchaSheetView.swift

import SwiftUI
import WebKit
import SzkolnyCore

public struct RecaptchaSheetView: View {
    public let challenge: UserActionChallenge
    public let onComplete: (String?) -> Void

    @State private var isLoadingPage = true

    public init(challenge: UserActionChallenge, onComplete: @escaping (String?) -> Void) {
        self.challenge = challenge
        self.onComplete = onComplete
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.shield")
                        .font(.title3)
                        .foregroundStyle(Color.accentColor)
                    Text("Potwierdź, że nie jesteś robotem, aby kontynuować logowanie do Portalu Librus.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                }
                .padding()
                .background(Color(.secondarySystemGroupedBackground))

                Divider()

                ZStack {
                    RecaptchaWebView(
                        challenge: challenge,
                        isLoading: $isLoadingPage,
                        onTokenReceived: { token in
                            onComplete(token)
                        }
                    )

                    if isLoadingPage {
                        ProgressView("Ładowanie weryfikacji...")
                            .padding(20)
                            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
            }
            .navigationTitle("Weryfikacja reCAPTCHA")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Anuluj") {
                        onComplete(nil)
                    }
                }
            }
        }
    }
}

private struct RecaptchaWebView: UIViewRepresentable {
    let challenge: UserActionChallenge
    @Binding var isLoading: Bool
    let onTokenReceived: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(isLoading: $isLoading, onTokenReceived: onTokenReceived)
    }

    func makeUIView(context: Context) -> WKWebView {
        let contentController = WKUserContentController()
        let proxy = WeakScriptMessageHandler(delegate: context.coordinator)
        contentController.add(proxy, name: "recaptchaCallback")

        let config = WKWebViewConfiguration()
        config.userContentController = contentController
        config.defaultWebpagePreferences.allowsContentJavaScript = true

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.isOpaque = false
        webView.backgroundColor = .systemBackground

        if case let .recaptcha(siteKey, referer, userAgent) = challenge {
            webView.customUserAgent = userAgent
            let escapedSiteKey = siteKey
                .replacingOccurrences(of: "\"", with: "&quot;")
                .replacingOccurrences(of: "<", with: "&lt;")
                .replacingOccurrences(of: ">", with: "&gt;")

            let html = """
            <!doctype html>
            <html lang="pl">
            <head>
              <meta charset="utf-8">
              <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0">
              <style>
                html, body {
                  margin: 0;
                  padding: 0;
                  height: 100%;
                  display: flex;
                  align-items: center;
                  justify-content: center;
                  background: transparent;
                  font-family: -apple-system, BlinkMacSystemFont, sans-serif;
                }
                .container {
                  display: flex;
                  flex-direction: column;
                  align-items: center;
                  padding: 16px;
                }
              </style>
              <script src="https://www.google.com/recaptcha/api.js?hl=pl" async defer></script>
              <script>
                function onCaptchaSuccess(token) {
                  if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.recaptchaCallback) {
                    window.webkit.messageHandlers.recaptchaCallback.postMessage(token);
                  }
                }
              </script>
            </head>
            <body>
              <div class="container">
                <div class="g-recaptcha" data-sitekey="\(escapedSiteKey)" data-callback="onCaptchaSuccess"></div>
              </div>
            </body>
            </html>
            """
            let baseURL = URL(string: referer) ?? URL(string: "https://portal.librus.pl/")
            webView.loadHTMLString(html, baseURL: baseURL)
        }

        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "recaptchaCallback")
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        @Binding var isLoading: Bool
        let onTokenReceived: (String) -> Void
        private var didDeliverToken = false

        init(isLoading: Binding<Bool>, onTokenReceived: @escaping (String) -> Void) {
            self._isLoading = isLoading
            self.onTokenReceived = onTokenReceived
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            DispatchQueue.main.async {
                self.isLoading = false
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            DispatchQueue.main.async {
                self.isLoading = false
            }
        }

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            guard !didDeliverToken,
                  message.name == "recaptchaCallback",
                  let token = message.body as? String,
                  !token.isEmpty else {
                return
            }
            didDeliverToken = true
            DispatchQueue.main.async {
                self.onTokenReceived(token)
            }
        }
    }

    private final class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
        weak var delegate: WKScriptMessageHandler?

        init(delegate: WKScriptMessageHandler) {
            self.delegate = delegate
        }

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            delegate?.userContentController(userContentController, didReceive: message)
        }
    }
}
