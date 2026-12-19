import AppKit
import SwiftUI
import WorkspaceCore

struct SidebarView: View {
    @Environment(AppModel.self) private var model
    @Binding var showsCloneProject: Bool
    @State private var worktreeToRemove: EditorTarget?
    @State private var projectToDelete: Project?

    var body: some View {
        @Bindable var model = model
        List(selection: $model.selectedPath) {
            Label("Home", systemImage: "house").tag(AppModel.homeSelection as String?)
            if let snapshot = model.snapshot {
                // One flat ForEach, no Section per project: the list selects by the tag ForEach gives each of its
                // views, so a Section per project made every row of it select the same value.
                ForEach(rows(of: snapshot), id: \.selection) { item in
                    switch item {
                    case .project(let project): projectRow(project)
                    case .target(let target): row(target)
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom) {
            Button {
                showsCloneProject = true
            } label: {
                Label("Clone from GitHub", systemImage: "arrow.down.circle")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.borderless)
            .padding(8)
            .disabled(model.workspaceRootPath == nil)
            .help("Clone a GitHub repository into the workspace folder with the GitHub CLI")
        }
        .confirmationDialog("Remove the worktree \(worktreeToRemove?.name ?? "")?",
                            isPresented: Binding(get: { worktreeToRemove != nil },
                                                 set: { if !$0 { worktreeToRemove = nil } })) {
            Button("Remove Worktree", role: .destructive) {
                if let target = worktreeToRemove {
                    Task { await model.removeWorktree(target) }
                }
            }
        } message: {
            Text("Git removes the folder. Git refuses when the worktree has changes that are not committed. The branch stays.")
        }
        .confirmationDialog("Delete the project \(projectToDelete?.name ?? "")?",
                            isPresented: Binding(get: { projectToDelete != nil },
                                                 set: { if !$0 { projectToDelete = nil } })) {
            Button("Move to Trash", role: .destructive) {
                if let project = projectToDelete {
                    Task { await model.deleteProject(project) }
                }
            }
        } message: {
            Text("The app stops the editors of the project and moves the project folder and its \(projectToDelete?.worktrees.count ?? 0) worktrees to the Trash. Commits that are not pushed and changes that are not committed stay only in the Trash.")
        }
    }

    private enum SidebarItem {
        case project(Project)
        case target(EditorTarget)

        /// The value of `AppModel.selectedPath` that selects this row.
        var selection: String {
            switch self {
            case .project(let project): WorkspaceSnapshot.selection(ofProject: project.path)
            case .target(let target): target.path
            }
        }
    }

    private func rows(of snapshot: WorkspaceSnapshot) -> [SidebarItem] {
        snapshot.projects.flatMap { [.project($0), .target($0.mainCheckout)] + $0.worktrees.map(SidebarItem.target) }
    }

    /// The project itself: its page shows the history and starts no container.
    private func projectRow(_ project: Project) -> some View {
        HStack {
            Image(systemName: "book.closed").foregroundStyle(.secondary)
            Text(project.name).font(.headline).lineLimit(1)
            Spacer()
            Menu {
                projectMenu(project)
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Add a worktree or delete the project")
        }
        .padding(.top, 8)
        .tag(WorkspaceSnapshot.selection(ofProject: project.path) as String?)
        .contextMenu { projectMenu(project) }
    }

    @ViewBuilder
    private func projectMenu(_ project: Project) -> some View {
        ForEach(NewWorktreeMode.allCases) { mode in
            Button(mode.menuTitle) { model.newWorktreeRequest = NewWorktreeRequest(projectPath: project.path, mode: mode) }
        }
        Divider()
        Button("Delete Project…", role: .destructive) { projectToDelete = project }
    }

    private func row(_ target: EditorTarget) -> some View {
        HStack(spacing: 6) {
            Spacer().frame(width: 10)
            Image(systemName: target.kind == .mainCheckout ? "folder" : "arrow.triangle.branch")
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 1) {
                Text(target.kind == .mainCheckout ? "\(target.name) (main checkout)" : target.name)
                    .lineLimit(1)
                if let branch = target.branch {
                    HStack(spacing: 4) {
                        Text(branch).lineLimit(1)
                        if let sync = model.branchSyncs[target.path], !sync.label.isEmpty {
                            Text(sync.label).monospacedDigit()
                                .help("\(sync.behind) commits behind and \(sync.ahead) commits ahead of the upstream branch")
                        }
                    }
                    .font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            statusDot(for: target)
        }
        .tag(target.path as String?)
        .contextMenu {
            if model.sessions[target.path] != nil {
                Button("Restart Editor") { model.restartEditor(for: target) }
                Button("Stop Editor") { Task { await model.stopEditor(for: target) } }
            }
            if target.branch != nil {
                Button("Update Branch") { Task { await model.update(target) } }
                    .disabled((model.branchSyncs[target.path]?.behind ?? 0) == 0)
            }
            Button("Show in Finder") {
                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: target.path)])
            }
            if target.kind == .worktree {
                Divider()
                Button("Remove Worktree…", role: .destructive) { worktreeToRemove = target }
            }
        }
    }

    @ViewBuilder
    private func statusDot(for target: EditorTarget) -> some View {
        switch model.sessions[target.path]?.state {
        case .running:
            Circle().fill(.green).frame(width: 7, height: 7).help("Editor is running")
        case .starting:
            ProgressView().controlSize(.mini).help("Editor is starting")
        case .failed, .missingContainerTool:
            Circle().fill(.red).frame(width: 7, height: 7).help("Editor did not start")
        case .none:
            EmptyView()
        }
    }
}
