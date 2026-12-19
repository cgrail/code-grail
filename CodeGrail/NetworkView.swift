import SwiftUI
import WorkspaceCore

/// The hosts that the container of `path` connects to, from the log of its firewall, the most recent first.
struct NetworkView: View {
    @Environment(AppModel.self) private var model
    let path: String
    @State private var connections: [NetworkConnection] = []
    /// The owner of each address without a host name. An empty owner marks a failed lookup.
    @State private var owners: [String: String] = [:]

    var body: some View {
        Group {
            if !model.settings.firewallEnabled {
                ContentUnavailableView("The Firewall Is Off", systemImage: "network",
                                       description: Text("The firewall writes the network log. Turn it on in the settings and restart the editor."))
            } else if connections.isEmpty {
                ContentUnavailableView("No Connections Yet", systemImage: "network",
                                       description: Text("New connections of the container show here."))
            } else {
                TimelineView(.periodic(from: .now, by: 15)) { context in
                    Table(connections) {
                        TableColumn("Time") { connection in
                            if let lastSeen = connection.lastSeen {
                                Text(lastSeen < context.date.addingTimeInterval(-60) ? lastSeen.formatted(.relative(presentation: .named)) : "just now")
                                    .help(lastSeen.formatted(date: .abbreviated, time: .standard))
                            }
                        }
                        .width(110)
                        TableColumn("Host") { Text($0.host ?? $0.address).help($0.address) }
                        TableColumn("About") { connection in
                            let owner = owners[connection.address].flatMap { $0.isEmpty ? nil : "Network of \($0). " } ?? ""
                            let about = connection.host.map { KnownHosts.about($0) ?? "" } ?? owner + "No host name in the log."
                            Text(about).foregroundStyle(.secondary).help(about)
                        }
                        TableColumn("Port") { Text(String($0.port)).monospacedDigit() }.width(60)
                        TableColumn("Status") { connection in
                            Label(connection.isAllowed ? "Allowed" : "Blocked",
                                  systemImage: connection.isAllowed ? "checkmark.circle" : "xmark.octagon")
                                .foregroundStyle(connection.isAllowed ? Color.secondary : Color.red)
                        }
                        .width(100)
                        TableColumn("Connections") { Text(String($0.count)).monospacedDigit() }.width(90)
                    }
                }
            }
        }
        .background(.background)
        .task(id: path) {
            while !Task.isCancelled {
                if let latest = await model.connections(path: path) {
                    connections = latest
                    for address in Set(connections.filter { $0.host == nil }.map(\.address)) where owners[address] == nil {
                        owners[address] = await AddressOwner.lookUp(address) ?? ""
                    }
                }
                try? await Task.sleep(for: .seconds(3))
            }
        }
    }
}

extension AppModel {
    /// The connections of the container of `path`, the most recent first, or `nil` while it has no container.
    func connections(path: String) async -> [NetworkConnection]? {
        guard let name = sessions[path]?.containerName,
              let output = await containers.output(containerName: name) else { return nil }
        return NetworkLog.connections(in: output)
    }
}
