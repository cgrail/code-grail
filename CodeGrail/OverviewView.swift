import AppKit
import SwiftUI
import WorkspaceCore

/// The state of one project or worktree at a glance: its branch, its editor and its ports.
struct OverviewView: View {
    @Environment(AppModel.self) private var model
    let target: EditorTarget

    var body: some View {
        let session = model.sessions[target.path]
        Form {
            Section {
                LabeledContent("Branch", value: target.branch ?? "detached")
                if let sync = model.branchSyncs[target.path], !sync.label.isEmpty {
                    LabeledContent("Upstream", value: sync.label)
                }
                LabeledContent("Folder") { Text(target.path).textSelection(.enabled) }
            } header: {
                Text(target.name).font(.title.weight(.semibold))
            }
            Section("Container") {
                LabeledContent("Status", value: statusText(session?.state))
                if let session {
                    LabeledContent("Name") { Text(session.containerName).textSelection(.enabled) }
                }
                HStack {
                    ForEach(WorkView.openable, id: \.self) { view in
                        Button("Open \(view.title)") { model.terminals.pickedViews[target.path] = view }
                    }
                    Spacer()
                    Button(session == nil ? "Start" : "Restart") { model.restartEditor(for: target) }
                }
            }
            if let ports = session?.ports, !ports.isEmpty {
                Section("Ports") {
                    ForEach(ports) { port in
                        LabeledContent("Port \(port.containerPort)") {
                            Button("Open localhost:\(port.hostPort)") {
                                if let url = URL(string: "http://localhost:\(port.hostPort)") { NSWorkspace.shared.open(url) }
                            }
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .background(.background)
    }

    private func statusText(_ state: EditorState?) -> String {
        switch state {
        case .starting(let step): return step.label
        case .running: return "Running"
        case .failed(let message): return "Failed: " + message
        case .missingContainerTool: return "The container tool is missing"
        case nil: return "Stopped"
        }
    }
}
