import AppKit
import SwiftUI
import WorkspaceCore

struct SidebarView: View {
    @Environment(AppModel.self) private var model
    @State private var worktreeToRemove: EditorTarget?
    @State private var projectToDelete: Project?
    @State private var newWorktree: NewWorktreeRequest?

    var body: some View {
        @Bindable var model = model
        List(selection: $model.selectedPath) {
            if let snapshot = model.snapshot {
                ForEach(snapshot.projects) { project in
                    Section {
                        row(project.mainCheckout)
                        ForEach(project.worktrees) { worktree in
                            row(worktree)
                        }
                    } header: {
                        header(project)
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom) {
            if let root = model.settings.workspaceRootPath {
                Button {
                    model.chooseWorkspaceRoot()
                } label: {
                    Label((root as NSString).lastPathComponent, systemImage: "folder")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.borderless)
                .padding(8)
                .help(root)
            }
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
        .sheet(item: $newWorktree) { request in
            NewWorktreeSheet(projectPath: request.projectPath, mode: request.mode)
        }
    }

    private func header(_ project: Project) -> some View {
        HStack {
            Text(project.name)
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
        .contextMenu { projectMenu(project) }
    }

    @ViewBuilder
    private func projectMenu(_ project: Project) -> some View {
        Button("New Branch…") { newWorktree = NewWorktreeRequest(projectPath: project.path, mode: .newBranch) }
        Button("Check Out Branch…") { newWorktree = NewWorktreeRequest(projectPath: project.path, mode: .existingBranch) }
        Button("Check Out Pull Request…") { newWorktree = NewWorktreeRequest(projectPath: project.path, mode: .pullRequest) }
        Divider()
        Button("Delete Project…", role: .destructive) { projectToDelete = project }
    }

    private func row(_ target: EditorTarget) -> some View {
        HStack(spacing: 6) {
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

/// Opens the new worktree sheet for one project.
private struct NewWorktreeRequest: Identifiable {
    let projectPath: String
    let mode: NewWorktreeMode
    var id: String { projectPath + mode.rawValue }
}
