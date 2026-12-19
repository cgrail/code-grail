import SwiftUI
import WorkspaceCore

/// The container of a worktree in the overview: its status, its buttons and its resource use.
struct ContainerSection: View {
    @Environment(AppModel.self) private var model
    let target: EditorTarget
    /// The connections that the firewall blocked, or `nil` when the firewall is off.
    let blocked: Int?
    @State private var stats: ContainerStats?

    var body: some View {
        let session = model.sessions[target.path]
        Section("Container") {
            HStack(spacing: 8) {
                status(session?.state)
                if let session {
                    Text(session.containerName).foregroundStyle(.secondary).textSelection(.enabled)
                }
                Spacer()
                ForEach(WorkView.openable, id: \.self) { view in
                    Button { model.terminals.pickedViews[target.path] = view } label: {
                        if view == .editor {
                            // The brand rules of VS Code allow its blue icon, unchanged, with the words "Open in VS Code".
                            Label { Text("Open in VS Code") } icon: {
                                Image("VSCodeIcon").resizable().scaledToFit().frame(width: 14, height: 14)
                            }
                        } else {
                            Text("Open \(view.title)")
                        }
                    }
                }
                Button(session == nil ? "Start" : "Restart") { model.restartEditor(for: target) }
            }
            if let stats {
                HStack(spacing: 16) {
                    Label(stats.cpu.formatted(.percent.precision(.fractionLength(0...1))), systemImage: "cpu")
                        .help("CPU use, where 100% is one full CPU")
                    Label(stats.memoryBytes.formatted(.byteCount(style: .memory)) + " of "
                          + stats.memoryLimitBytes.formatted(.byteCount(style: .memory)), systemImage: "memorychip")
                        .help("Memory use")
                    Label("↓ " + stats.receivedBytes.formatted(.byteCount(style: .file))
                          + "  ↑ " + stats.sentBytes.formatted(.byteCount(style: .file)), systemImage: "network")
                        .help("Data that the container received and sent since it started")
                    if let blocked {
                        Label("\(blocked) blocked", systemImage: "xmark.octagon")
                            .foregroundStyle(blocked > 0 ? Color.red : Color.secondary)
                            .help("Connections that the firewall blocked")
                    }
                }
                .font(.callout)
                .foregroundStyle(.secondary)
                .monospacedDigit()
            }
        }
        .task(id: target.path) {
            while !Task.isCancelled {
                if let name = model.sessions[target.path]?.containerName {
                    stats = await model.containers.stats(containerName: name)
                } else {
                    stats = nil
                }
                try? await Task.sleep(for: .seconds(3))
            }
        }
    }

    private func status(_ state: EditorState?) -> some View {
        let (text, icon, color): (String, String, Color) = switch state {
        case .starting(let step): (step.label, "hourglass.circle.fill", .orange)
        case .running: ("Running", "play.circle.fill", .green)
        case .failed(let message): ("Failed: " + message, "exclamationmark.triangle.fill", .red)
        case .missingContainerTool: ("The container tool is missing", "exclamationmark.triangle.fill", .red)
        case nil: ("Stopped", "stop.circle", .secondary)
        }
        return Label { Text(text).lineLimit(1).help(text) } icon: { Image(systemName: icon).foregroundStyle(color) }
    }
}
