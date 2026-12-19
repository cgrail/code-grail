import SwiftUI
import WorkspaceCore

/// The page of a git project: its worktrees and the history of the main checkout. It starts no container.
struct ProjectPage: View {
    @Environment(AppModel.self) private var model
    let project: Project
    @State private var commits: [Commit] = []
    @State private var historyMessage: String?

    var body: some View {
        Form {
            Section {
                LabeledContent("Folder") { Text(project.path).textSelection(.enabled) }
                HStack {
                    ForEach(NewWorktreeMode.allCases) { mode in
                        Button(mode.menuTitle) {
                            model.newWorktreeRequest = NewWorktreeRequest(projectPath: project.path, mode: mode)
                        }
                    }
                }
            } header: {
                Text(project.name).font(.title.weight(.semibold))
            }
            Section("Worktrees") {
                ForEach([project.mainCheckout] + project.worktrees) { target in
                    LabeledContent {
                        Button("Open") { model.selectedPath = target.path }
                    } label: {
                        Label(target.name, systemImage: target.kind == .mainCheckout ? "folder" : "arrow.triangle.branch")
                        Text([target.branch ?? "detached", model.branchSyncs[target.path]?.label ?? ""]
                            .filter { !$0.isEmpty }.joined(separator: "  "))
                            .monospacedDigit()
                    }
                }
            }
            // Show All would select the main checkout and start its container, so the section grows in place.
            CommitsSection(branch: project.mainCheckout.branch, commits: commits, message: historyMessage)
        }
        .formStyle(.grouped)
        .background(.background)
        .readsHistory(of: project.path, runner: model.runner, into: $commits, message: $historyMessage)
    }
}
