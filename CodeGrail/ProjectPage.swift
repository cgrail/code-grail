import AppKit
import SwiftUI
import WorkspaceCore

/// The page of a git project with worktrees: its worktrees, the open pull requests without a worktree, and the history
/// of the main checkout. It starts no container.
struct ProjectPage: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    let project: Project
    @State private var historyMessage: String?

    private var content: OverviewContent { model.overviews[project.path] }

    var body: some View {
        CardPage {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 16) {
                    PageIcon(systemImage: "folder")
                    VStack(alignment: .leading, spacing: 8) {
                        Text(project.name).font(.largeTitle.weight(.bold)).lineLimit(1)
                        FolderLine(path: project.path)
                        if let remote = project.remote { RemoteLine(remote: remote) }
                        if model.context(of: project) != nil { ProjectSummary(project: project) }
                    }
                }
                HStack(spacing: 12) {
                    ForEach(model.newWorktreeModes(projectPath: project.path)) { mode in
                        ActionCardButton(systemImage: mode.systemImage, title: mode.menuTitle, detail: mode.detail) {
                            model.newWorktreeRequest = NewWorktreeRequest(projectPath: project.path, mode: mode)
                        }
                    }
                }
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 8)
            worktreesCard
            ProjectGitCards(project: project)
            // Git of the project page, not of the main checkout: a selection of the main checkout starts its container.
            HistoryCard(branch: project.mainCheckout.branch, commits: content.commits, message: historyMessage, open: { hash in
                model.terminals.showProjectGit(path: project.path, commit: hash)
            }, showAll: {
                model.terminals.showProjectGit(path: project.path, commit: nil)
            })
            sandboxCard
            DiskSpaceCard(projects: [project])
        }
        .readsHistory(of: project.path, runner: model.runner, into: model.overviewCommits(project.path), message: $historyMessage)
    }

    /// The **Sandbox** card in the overview of a folder has the network and the other settings, and the **Container** card the memory.
    private var sandboxCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardHeader("Default Sandbox for New Worktrees", systemImage: "lock.shield") { EmptyView() }
            Text("New Worktree selects this sandbox first. The folders that the project has now stay where they are.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            SandboxOptions(projectPath: project.path, selected: model.settings.runtime(projectPath: project.path)) {
                model.settings.setDefaultRuntime($0, for: project)
            }
        }
        .card()
    }

    private var worktreesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardHeader("Worktrees", systemImage: "arrow.triangle.branch") { EmptyView() }
            ForEach(Array(([project.mainCheckout] + project.worktrees).enumerated()), id: \.element.id) { index, target in
                if index > 0 { Divider() }
                Button { model.selectedPath = target.path } label: {
                    HStack(spacing: 12) {
                        IconBadge(systemImage: target.kind == .mainCheckout ? "folder" : "arrow.triangle.branch", color: theme.accent)
                        Text(target.name).fontWeight(.medium).lineLimit(1)
                        Text(target.branch ?? "detached").chip(theme.accent)
                        if let sync = model.branchSyncs[target.path], !sync.label.isEmpty {
                            Text(sync.label).monospacedDigit().chip()
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Show the folder \(target.name)")
            }
        }
        .card()
    }
}
