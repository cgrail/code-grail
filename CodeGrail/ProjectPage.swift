import AppKit
import SwiftUI
import WorkspaceCore

/// The page of a git project: its worktrees, the open pull requests without a worktree, and the history
/// of the main checkout. It starts no container.
struct ProjectPage: View {
    @Environment(AppModel.self) private var model
    let project: Project
    @State private var commits: [Commit] = []
    @State private var historyMessage: String?
    @State private var pullRequests: [PullRequest] = []
    @State private var shownPullRequests = 3
    @State private var hasMorePullRequests = false
    @State private var checkingOut: PullRequest.ID?
    @State private var pullRequestMessage: String?

    private var branches: [String?] { ([project.mainCheckout] + project.worktrees).map(\.branch) }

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
            if !pullRequests.isEmpty {
                pullRequestSection
            }
            // Show All would select the main checkout and start its container, so the section grows in place.
            CommitsSection(branch: project.mainCheckout.branch, commits: commits, message: historyMessage)
        }
        .formStyle(.grouped)
        .background(.background)
        .readsHistory(of: project.path, runner: model.runner, into: $commits, message: $historyMessage)
        .task(id: "\(project.path) \(shownPullRequests) \(branches)") { await loadPullRequests() }
    }

    private var pullRequestSection: some View {
        Section {
            ForEach(pullRequests) { pullRequest in
                LabeledContent {
                    Text(Age.text(of: pullRequest.createdAt))
                    if checkingOut == pullRequest.id {
                        ProgressView().controlSize(.small)
                    } else {
                        Button("Check Out") { checkOut(pullRequest) }
                            .disabled(checkingOut != nil)
                            .help("Fetch the pull request to the branch \(GitSync.pullRequestBranch(pullRequest.number)) and open it in a new worktree")
                    }
                } label: {
                    Button {
                        NSWorkspace.shared.open(pullRequest.url)
                    } label: {
                        Label("#\(pullRequest.number) \(pullRequest.title)", systemImage: "arrow.triangle.pull")
                    }
                    .buttonStyle(.link)
                    Text(pullRequest.author.login + " · " + pullRequest.headRefName)
                }
            }
            if let pullRequestMessage {
                Text(pullRequestMessage).foregroundStyle(.red).textSelection(.enabled)
            }
        } header: {
            HStack {
                Text("Pull Requests")
                Spacer()
                if hasMorePullRequests {
                    Button("Load More") { shownPullRequests += 10 }
                }
            }
        }
    }

    /// The newest open pull requests without a worktree. At most one per worktree drops out,
    /// so asking for that many more fills the list.
    private func loadPullRequests() async {
        let limit = shownPullRequests + branches.count
        let all = await HomeFeed(runner: model.runner).openPullRequests(of: project.path, limit: limit)
        pullRequests = Array(HomeFeed.notCheckedOut(all, branches: branches).prefix(shownPullRequests))
        hasMorePullRequests = all.count == limit
    }

    private func checkOut(_ pullRequest: PullRequest) {
        checkingOut = pullRequest.id
        pullRequestMessage = nil
        Task {
            do {
                try await model.createPullRequestWorktree(project: project, number: pullRequest.number)
            } catch {
                pullRequestMessage = error.localizedDescription
            }
            checkingOut = nil
        }
    }
}
