import AppKit
import SwiftUI
import WebKit
import WorkspaceCore

/// The GitHub page of a worktree in the window: its pull request if it has one, else its branch.
/// The web view keeps the GitHub sign-in between starts of the app.
// shortcut: the page loads again each time the tab shows. Keep the web views like the editors if that is too slow.
struct GitHubView: View {
    @Environment(AppModel.self) private var model
    let target: EditorTarget
    @State private var webView: GitHubWebView?
    @State private var isLoading = true

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Back", systemImage: "chevron.backward") { webView?.goBack() }
                    .help("Go back to the page before")
                Button("Reload", systemImage: "arrow.clockwise") { webView?.reload() }
                    .help("Load the page again")
                Spacer()
                Button("Open in Browser", systemImage: "safari") {
                    if let url = webView?.url { NSWorkspace.shared.open(url) }
                }
                .help("Open this page in the default browser of the Mac")
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            .disabled(webView == nil)
            .padding(8)
            Divider()
            if let webView {
                KeptAliveView(view: webView)
            } else if isLoading {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ContentUnavailableView("No GitHub Page", systemImage: "globe",
                                       description: Text("The remote origin of this worktree is not on GitHub."))
            }
        }
        .background(.background)
        .task {
            if let url = await GitHubPage(runner: model.runner).url(in: target.path, branch: target.branch) {
                let view = GitHubWebView()
                view.load(URLRequest(url: url))
                webView = view
            }
            isLoading = false
        }
    }
}

/// A web view that opens links for a new window in itself, so that GitHub stays in the tab.
final class GitHubWebView: WKWebView, WKUIDelegate {
    init() {
        super.init(frame: .zero, configuration: WKWebViewConfiguration())
        uiDelegate = self
        allowsBackForwardNavigationGestures = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = navigationAction.request.url { load(URLRequest(url: url)) }
        return nil
    }
}
