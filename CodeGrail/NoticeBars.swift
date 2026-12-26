import SwiftUI
import WorkspaceCore

/// Bars at the top of the content, in place of alerts: the last error, a link to a port that is not forwarded, the hosts that the firewall blocked, the sign-in of Claude Code in a Mac sandbox, and the question for the default view.
struct NoticeBars: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    @AppStorage("hidesSandboxSignInHint") private var hidesSignInHint = false
    @State private var needsClaudeSignIn = false

    var body: some View {
        VStack(spacing: 0) {
            if let message = model.errorMessage {
                bar(systemImage: "exclamationmark.triangle.fill", color: theme.danger) {
                    Text(message).textSelection(.enabled).lineLimit(4)
                } actions: {
                    Button("Ask Claude…") { model.askClaude(problem: message) }
                    Button { model.errorMessage = nil } label: { Image(systemName: "xmark") }
                        .buttonStyle(.borderless)
                        .help("Close")
                        .accessibilityLabel("Close")
                }
            }
            if let notice = model.portNotice {
                bar(systemImage: "powerplug", color: theme.warning) {
                    Text("No server of the container is forwarded on port \(String(notice.port)). Start the server, or forward the port anyway.")
                } actions: {
                    Button("Forward Port \(String(notice.port))") { model.forwardPort(of: notice) }
                        .help("Forward the port of this container to the Mac, then open \(notice.link)")
                    Button { model.portNotice = nil } label: { Image(systemName: "xmark") }
                        .buttonStyle(.borderless)
                        .help("Close")
                        .accessibilityLabel("Close")
                }
            }
            if let path = model.shownTerminalPath, let hosts = model.sessions[path]?.blockedHosts, let host = hosts.first {
                bar(systemImage: "network.badge.shield.half.filled", color: theme.warning) {
                    Text("The firewall blocked \(hosts.formatted()). Allow what you need, then run the command again.").lineLimit(4)
                } actions: {
                    if hosts.count == 1 {
                        Button("Allow \(host)") { model.allowHosts(hosts, path: path) }
                            .help("Add \(host) to Network Access of the project")
                    } else {
                        Menu("Allow") {
                            ForEach(hosts, id: \.self) { host in
                                Button(host) { model.allowHosts([host], path: path) }
                            }
                            Divider()
                            Button("All \(hosts.count) Hosts") { model.allowHosts(hosts, path: path) }
                        }
                        .fixedSize()
                        .help("Add hosts to Network Access of the project")
                    }
                    Button { model.dismissBlockedHosts(path: path) } label: { Image(systemName: "xmark") }
                        .buttonStyle(.borderless)
                        .help("Close")
                        .accessibilityLabel("Close")
                }
            }
            if needsClaudeSignIn && !hidesSignInHint && showsSandboxShell {
                bar(systemImage: "person.crop.circle.badge.questionmark", color: theme.accent) {
                    Text("Claude Code cannot use the sign-in of your Mac in the Mac sandbox. Run claude and sign in one time for all Mac sandboxes and containers. If the browser does not open, open the link that Claude Code shows.")
                } actions: {
                    Button { hidesSignInHint = true } label: { Image(systemName: "xmark") }
                        .buttonStyle(.borderless)
                        .help("Close and do not show again")
                        .accessibilityLabel("Close and do not show again")
                }
            }
            // With VS Code or the terminal hidden, there is no choice.
            if model.settings.defaultView == nil && model.selectedTarget != nil && model.settings.hiddenViews.allSatisfy({ !WorkView.openable.contains($0) }) {
                bar(systemImage: "questionmark.circle.fill", color: theme.accent) {
                    Text("Open projects in VS Code or in the terminal? Both run in the sandbox of the project. You can switch at the top of the window and change the default in the settings.")
                } actions: {
                    ForEach(WorkView.openable, id: \.self) { view in
                        Button(view.title) { model.settings.defaultView = view }
                    }
                }
            }
        }
        .task(id: model.shownTerminalPath) {
            guard let path = model.shownTerminalPath else { return }
            while !Task.isCancelled {
                await model.updateBlockedHosts(path: path)
                needsClaudeSignIn = model.selectedTarget.map { !MacSandbox(target: $0).isClaudeSignedIn } ?? false
                try? await Task.sleep(for: .seconds(3))
            }
        }
    }

    /// The selected tab of the shown terminal has a shell in a Mac sandbox. A shell on the Mac has the sign-in of the Mac.
    private var showsSandboxShell: Bool {
        guard let path = model.shownTerminalPath, let tab = model.terminals.tabs[path]?.selectedTab else { return false }
        return tab.panes.contains { if case .macSandbox = $0.profile { true } else { false } }
    }

    private func bar<Message: View, Actions: View>(systemImage: String, color: Color,
                                                   @ViewBuilder message: () -> Message,
                                                   @ViewBuilder actions: () -> Actions) -> some View {
        HStack(spacing: 10) {
            Image(systemName: systemImage).foregroundStyle(color)
            message().frame(maxWidth: .infinity, alignment: .leading)
            actions()
        }
        .font(.callout)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(color.opacity(0.12))
        .overlay(alignment: .bottom) { Divider() }
    }
}
