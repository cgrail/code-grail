import AppKit
import SwiftUI
import WorkspaceCore

/// A new server with a page in the container of a folder.
struct ServerNotice: Equatable {
    let id = UUID()
    let target: EditorTarget
    /// The port of the container.
    let port: Int
}

extension AppModel {
    /// Offers the pages of the servers that are new since the last report, or opens them, as the project has it.
    func noteServers(_ servers: Set<Int>, path: String) {
        // Without a change, the views must not update every 2 seconds.
        guard sessions[path]?.seenServers != servers else { return }
        let new = ServerPage.new(servers: servers, last: sessions[path]?.seenServers)
        sessions[path]?.seenServers = servers
        // A server that stopped can open its page again at its next start.
        sessions[path]?.openedServers.formIntersection(servers)
        guard !new.isEmpty, let target = snapshot?.target(withPath: path) else { return }
        for port in new { Task { await offerPage(of: port, target: target) } }
    }

    private func offerPage(of port: Int, target: EditorTarget) async {
        // A program like `vite --open` asks for its page just after the start. Its page must not open two times.
        try? await Task.sleep(for: .seconds(3))
        guard let forward = openForward(port, path: target.path), await ServerPage.exists(port: forward.hostPort),
              openForward(port, path: target.path) != nil, sessions[target.path]?.openedServers.contains(port) == false else { return }
        if settings.opensServerPages(projectPath: target.projectPath) {
            openServer(port, path: target.path)
        } else if selectedPath == target.path {
            serverNotice = ServerNotice(target: target, port: port)
        }
    }

    private func openForward(_ port: Int, path: String) -> PortForward? {
        sessions[path]?.openPorts.first { $0.containerPort == port }
    }

    /// Opens the page of the server on `port` of the container in the browser, with its port on the Mac.
    func openServer(_ port: Int, path: String) {
        guard let forward = openForward(port, path: path), let url = URL(string: "http://localhost:\(forward.hostPort)") else { return }
        sessions[path]?.openedServers.insert(port)
        NSWorkspace.shared.open(url)
    }
}

/// Says at the bottom of the window that a server started, and offers to open its page now or always for the project.
struct ServerToast: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model

    var body: some View {
        ZStack {
            if let notice = model.serverNotice, model.selectedPath == notice.target.path,
               model.sessions[notice.target.path]?.servers.contains(notice.port) == true {
                Toast(id: notice.id, text: "A server started on port \(String(notice.port)).", systemImage: "globe",
                      color: theme.accent, seconds: 15) {
                    Button("Open") { open(notice) }
                        .help("Open the page of the server in the browser")
                    Button("Always Open") {
                        model.settings.setOpensServerPages(true, projectPath: notice.target.projectPath)
                        open(notice)
                    }
                    .help("Open the pages of all new servers of this project in the browser. Port Forwarding in Network Access turns it off.")
                } close: { model.serverNotice = nil }
                .transition(.opacity)
            }
        }
        .animation(.default, value: model.serverNotice)
    }

    private func open(_ notice: ServerNotice) {
        model.openServer(notice.port, path: notice.target.path)
        model.serverNotice = nil
    }
}
