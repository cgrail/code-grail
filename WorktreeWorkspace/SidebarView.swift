import AppKit
import SwiftUI
import WorkspaceCore

struct SidebarView: View {
    @Environment(AppModel.self) private var model
    @State private var worktreeToRemove: EditorTarget?

    var body: some View {
        @Bindable var model = model
        List(selection: $model.selectedPath) {
            if let snapshot = model.snapshot {
                ForEach(snapshot.projects) { project in
                    Section(project.name) {
                        row(project.mainCheckout)
                        ForEach(project.worktrees) { worktree in
                            row(worktree)
                        }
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
    }

    private func row(_ target: EditorTarget) -> some View {
        HStack(spacing: 6) {
            Image(systemName: target.kind == .mainCheckout ? "folder" : "arrow.triangle.branch")
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 1) {
                Text(target.kind == .mainCheckout ? "\(target.name) (main checkout)" : target.name)
                    .lineLimit(1)
                if let branch = target.branch {
                    Text(branch).font(.caption).foregroundStyle(.secondary).lineLimit(1)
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
            Button("Push") { Task { await model.push(target) } }
                .disabled(target.branch == nil || model.pushingPath != nil)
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
        case .failed:
            Circle().fill(.red).frame(width: 7, height: 7).help("Editor did not start")
        case .none:
            EmptyView()
        }
    }
}
