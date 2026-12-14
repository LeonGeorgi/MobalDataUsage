import SwiftUI
import UsageKit
import WebKit

/// All credentials are entered in a private WebKit session on the provider's own site.
struct PortalView: View {
    let connected: (Snapshot) -> Void
    @Environment(\.dismiss) private var dismiss
    @StateObject private var browser = PortalBrowser()
    @State private var saving = false
    @State private var message: LocalizedStringKey?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 8) {
                    Label("myaccount.mobal.com", systemImage: "lock.fill")
                        .font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    Text("Sign in, then open Services → Check Data Usage for the SIM you want to use.")
                        .font(.subheadline)
                    if let issue = message ?? browser.issue {
                        Text(issue).font(.footnote).foregroundStyle(.red)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                if browser.loading { ProgressView().progressViewStyle(.linear) }
                Divider()
                WebPanel(view: browser.view)
                Divider()
                Button {
                    Task { await save() }
                } label: {
                    HStack {
                        if saving { ProgressView() }
                        Text("Use this SIM").fontWeight(.semibold)
                    }.frame(maxWidth: .infinity).padding(.vertical, 5)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!browser.hasContract || saving || browser.loading)
                .padding()
            }
            .navigationTitle("Connect to Mobal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.disabled(saving)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { message = nil; browser.reload() } label: {
                        Label("Reload", systemImage: "arrow.clockwise")
                    }
                }
            }
            .interactiveDismissDisabled(saving)
            .onDisappear { browser.view.stopLoading() }
        }
    }

    @MainActor private func save() async {
        saving = true
        defer { saving = false }
        message = nil
        do {
            let snapshot = try await browser.connect()
            connected(snapshot)
            dismiss()
        } catch PortalError.pending {
            message = "Mobal is checking your usage. Wait for the balance, then tap again."
        } catch is Vault.Failure {
            message = "Check the App Group and signing team in Xcode."
        } catch PortalError.signIn {
            message = "Sign in to Mobal again and select your SIM."
        } catch {
            message = "No confirmed balance found. Open Check Data Usage and wait for the result."
        }
    }
}

private struct WebPanel: UIViewRepresentable {
    let view: WKWebView
    func makeUIView(context: Context) -> WKWebView { view }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

@MainActor
private final class PortalBrowser: NSObject, ObservableObject, WKNavigationDelegate {
    let view: WKWebView
    @Published var hasContract = false
    @Published var loading = true
    @Published var issue: LocalizedStringKey?

    override init() {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        view = WKWebView(frame: .zero, configuration: configuration)
        super.init()
        view.navigationDelegate = self
        view.allowsBackForwardNavigationGestures = true
        view.load(URLRequest(url: Contract.home))
    }

    func reload() {
        if view.url == nil { view.load(URLRequest(url: Contract.home)) }
        else { view.reload() }
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if action.targetFrame?.isMainFrame == false {
            decisionHandler(.allow)
            return
        }
        guard let url = action.request.url, Contract.isPortal(url) else {
            decisionHandler(.cancel)
            issue = "Only the Mobal account site opens here."
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        loading = true
        hasContract = false
        issue = nil
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        loading = false
        hasContract = webView.url.flatMap { Contract(url: $0) } != nil
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        failed(error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        failed(error)
    }

    private func failed(_ error: Error) {
        guard (error as NSError).code != NSURLErrorCancelled else { return }
        loading = false
        issue = "Couldn’t load Mobal. Check your connection and reload."
    }

    func connect() async throws -> Snapshot {
        guard let url = view.url, let contract = Contract(url: url), !view.isLoading else {
            throw PortalError.pending
        }
        let result = try await view.evaluateJavaScript("document.querySelector('#data-usage-section')?.outerHTML ?? ''")
        guard let card = result as? String else { throw PortalError.unexpectedPage }
        guard case let .complete(usage) = try Portal.parse(card) else { throw PortalError.pending }
        let store = view.configuration.websiteDataStore.httpCookieStore
        let cookies = await store.allCookies()
        guard view.url == url, !view.isLoading else { throw PortalError.pending }
        let session = cookies.compactMap { SessionCookie($0, for: contract) }
        return try await UsageStore.shared.connect(contract, cookies: session, usage: usage)
    }
}
