import Foundation
import WorkspaceCore

/// The hosts that the firewall blocked while the user looks at the terminal. A bar offers to allow them.
extension AppModel {
    /// The selected folder while its terminal shows and its container or VM runs, or `nil`.
    var shownTerminalPath: String? {
        guard !showsSubView, shownView == .terminal, let path = selectedTarget?.path,
              case .running = sessions[path]?.state else { return nil }
        return path
    }

    /// Reads the hosts that the firewall of the folder blocked since its container or VM started.
    func updateBlockedHosts(path: String) async {
        guard let name = sessions[path]?.containerName, ContainerSpec.isContainer(name) || TartVM.isVM(name) else { return }
        let blocked = TartVM.isVM(name) ? vmProxies[name]?.blockedHosts ?? []
            : await connections(path: path)?.filter { !$0.isAllowed }.compactMap(\.host) ?? []
        // Read the settings after the wait: the user can allow a host in the meantime.
        guard let session = sessions[path], session.containerName == name,
              let projectPath = snapshot?.target(withPath: path)?.projectPath else { return }
        let hosts = BlockedHosts.offered(blocked, allowed: settings.containerSettings(projectPath: projectPath).extraAllowedHosts,
                                         dismissed: session.dismissedHosts)
        if session.blockedHosts != hosts { sessions[path]?.blockedHosts = hosts }
    }

    func dismissBlockedHosts(path: String) {
        guard let hosts = sessions[path]?.blockedHosts else { return }
        sessions[path]?.dismissedHosts.formUnion(hosts)
        sessions[path]?.blockedHosts = []
    }

    /// Adds `hosts` to **Network Access** of the project of `path`, and to the firewall of its containers and VMs that run.
    func allowHosts(_ hosts: [String], path: String) {
        guard let projectPath = snapshot?.target(withPath: path)?.projectPath else { return }
        var access = settings.networkAccess(projectPath: projectPath, name: (projectPath as NSString).lastPathComponent)
        access.hosts = hosts.reduce(access.hosts) { FirewallChange.allow($1).applied(to: $0) }
        settings.setNetworkAccess(access, projectPath: projectPath)
        let names = sessions.filter { snapshot?.target(withPath: $0.key)?.projectPath == projectPath }.map(\.value.containerName)
        for path in sessions.keys { sessions[path]?.blockedHosts.removeAll(where: hosts.contains) }
        Task {
            var failed: Set<String> = []
            for name in names where ContainerSpec.isContainer(name) || TartVM.isVM(name) {
                for host in hosts {
                    if TartVM.isVM(name) { vmProxies[name]?.allow(host) }
                    else if await !containers.allow(host: host, containerName: name) { failed.insert(host) }
                }
            }
            if !failed.isEmpty {
                errorMessage = "The running firewall could not add \(failed.sorted().formatted()). Network Access has the change: restart the editor to use it."
            }
        }
    }
}
