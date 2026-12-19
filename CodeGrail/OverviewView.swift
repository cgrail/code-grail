import AppKit
import SwiftUI
import WorkspaceCore

/// The state of one project or worktree at a glance: its branch, its editor, its ports,
/// its last network connections and its git history.
struct OverviewView: View {
    @Environment(AppModel.self) private var model
    let target: EditorTarget
    @State private var connections: [NetworkConnection] = []
    @State private var commits: [Commit] = []
    @State private var historyMessage: String?
    @State private var showsAllCommits = false
    @State private var mainStatus: MainStatus?
    @State private var isSyncing = false
    @State private var confirmsReset = false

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
                HStack {
                    Text(target.name).font(.title.weight(.semibold))
                    Spacer()
                    Button("Refresh", systemImage: "arrow.clockwise") { Task { await model.refresh() } }
                        .help("Read the projects and worktrees again, and fetch all projects")
                }
            }
            // Also for the main branch itself: its local commits can differ from those of origin.
            if let mainStatus {
                mainSection(mainStatus)
            }
            Section("Container") {
                LabeledContent("Status", value: statusText(session?.state))
                if let session {
                    LabeledContent("Name") { Text(session.containerName).textSelection(.enabled) }
                }
                HStack {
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
            Section {
                if let historyMessage {
                    Text(historyMessage).foregroundStyle(.secondary)
                }
                ForEach(showsAllCommits ? commits : Array(commits.prefix(3))) { CommitRow(commit: $0) }
            } header: {
                HStack {
                    Text("History of " + (target.branch ?? "HEAD"))
                    Spacer()
                    if commits.count > 3 {
                        Button(showsAllCommits ? "Show Less" : "Show All") { showsAllCommits.toggle() }
                    }
                }
            }
            if session != nil, model.settings.firewallEnabled {
                Section {
                    if connections.isEmpty {
                        Text("No connections yet.").foregroundStyle(.secondary)
                    }
                    ForEach(connections.prefix(3)) { connection in
                        LabeledContent {
                            if let lastSeen = connection.lastSeen {
                                Text(lastSeen, format: .relative(presentation: .named))
                            }
                        } label: {
                            Label(connection.host ?? connection.address,
                                  systemImage: connection.isAllowed ? "checkmark.circle" : "xmark.octagon")
                                .foregroundStyle(connection.isAllowed ? Color.primary : Color.red)
                        }
                    }
                } header: {
                    HStack {
                        Text("Network")
                        Spacer()
                        Button("Show All") { model.terminals.pickedViews[target.path] = .network }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .background(.background)
        .readsHistory(of: target.path, runner: model.runner, into: $commits, message: $historyMessage)
        .task(id: target.path) {
            // The container can commit or change files at any time.
            while !Task.isCancelled {
                if !isSyncing { mainStatus = await model.gitSync.mainStatus(of: target) }
                try? await Task.sleep(for: .seconds(5))
            }
        }
        .task(id: target.path) {
            while !Task.isCancelled {
                connections = await model.connections(path: target.path) ?? []
                try? await Task.sleep(for: .seconds(3))
            }
        }
    }

    private func mainSection(_ status: MainStatus) -> some View {
        Section("Main Branch") {
            LabeledContent(status.main) {
                Text(status.sync.label.isEmpty ? "Up to date" : status.sync.label).monospacedDigit()
            }
            if status.hasChanges {
                Text("The worktree has changes that are not committed. Commit them to update the branch.")
                    .foregroundStyle(.secondary)
            }
            HStack {
                ForEach(MainSyncAction.allCases, id: \.self) { action in
                    let blocker = status.blocker(for: action)
                    Button(action.title(main: status.main)) {
                        if action == .reset { confirmsReset = true } else { run(action, main: status.main) }
                    }
                    .disabled(blocker != nil || isSyncing)
                    .help(blocker ?? "")
                }
                if isSyncing { ProgressView().controlSize(.small) }
            }
        }
        .confirmationDialog("Reset \(target.branch ?? "the branch") to \(status.main)?", isPresented: $confirmsReset) {
            Button("Reset", role: .destructive) { run(.reset, main: status.main) }
        } message: {
            Text("The branch loses its \(status.sync.ahead) own commits. Commits that you pushed stay on the remote.")
        }
    }

    private func run(_ action: MainSyncAction, main: String) {
        isSyncing = true
        Task {
            await model.sync(target, with: main, action)
            mainStatus = await model.gitSync.mainStatus(of: target)
            isSyncing = false
        }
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
