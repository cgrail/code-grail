import SwiftUI
import WorkspaceCore

/// The page of a git project: its worktrees and the history of the main checkout. It starts no container.
struct ProjectPage: View {
    @Environment(AppModel.self) private var model
    let project: Project

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(project.name).font(.largeTitle.weight(.semibold))
                    Text(project.path).foregroundStyle(.secondary).textSelection(.enabled)
                }
                Spacer()
                ForEach(NewWorktreeMode.allCases) { mode in
                    Button(mode.menuTitle) {
                        model.newWorktreeRequest = NewWorktreeRequest(projectPath: project.path, mode: mode)
                    }
                }
            }
            .padding(20)
            section("Worktrees")
            ForEach([project.mainCheckout] + project.worktrees) { target in
                Button {
                    model.selectedPath = target.path
                } label: {
                    HStack {
                        Image(systemName: target.kind == .mainCheckout ? "folder" : "arrow.triangle.branch")
                        Text(target.name)
                        Text(target.branch ?? "detached").foregroundStyle(.secondary)
                        if let sync = model.branchSyncs[target.path], !sync.label.isEmpty {
                            Text(sync.label).monospacedDigit().foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("Open").foregroundStyle(.tint)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 20).padding(.vertical, 4)
            }
            section("History of " + (project.mainCheckout.branch ?? "HEAD"))
            HistoryView(path: project.path)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.background)
    }

    private func section(_ title: String) -> some View {
        Text(title).font(.headline).padding(.horizontal, 20).padding(.top, 16).padding(.bottom, 6)
    }
}
