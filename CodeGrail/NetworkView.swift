import SwiftUI
import WorkspaceCore

/// The hosts that the container of `path` connects to, from the log of its firewall.
struct NetworkView: View {
    @Environment(AppModel.self) private var model
    let path: String
    @State private var connections: [NetworkConnection] = []

    var body: some View {
        Group {
            if !model.settings.firewallEnabled {
                ContentUnavailableView("The Firewall Is Off", systemImage: "network",
                                       description: Text("The firewall writes the network log. Turn it on in the settings and restart the editor."))
            } else if connections.isEmpty {
                ContentUnavailableView("No Connections Yet", systemImage: "network",
                                       description: Text("New connections of the container show here."))
            } else {
                Table(connections) {
                    TableColumn("Host") { Text($0.host ?? $0.address).help($0.address) }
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
        .background(.background)
        .task(id: path) {
            while !Task.isCancelled {
                if let name = model.sessions[path]?.containerName,
                   let output = await model.containers.output(containerName: name) {
                    connections = NetworkLog.connections(in: output)
                }
                try? await Task.sleep(for: .seconds(3))
            }
        }
    }
}
