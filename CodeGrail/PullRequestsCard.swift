import AppKit
import SwiftUI
import WorkspaceCore

/// The open pull requests of a project without a worktree, on the page of the project or in the overview of its only folder.
/// The card has the space above it, because without pull requests it shows nothing.
struct PullRequestsCard: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    let project: Project
    @State private var shownPullRequests = 3
    @State private var checkingOut: PullRequest.ID?
    @State private var pullRequestMessage: String?

    private var content: OverviewContent { model.overviews[project.path] }
    private var pullRequests: [PullRequest] {
        Array(HomeFeed.notCheckedOut(content.pullRequests, branches: branches).prefix(shownPullRequests))
    }
    /// At most one pull request per worktree drops out, so asking for that many more fills the list.
    private var pullRequestLimit: Int { shownPullRequests + branches.count }
    private var branches: [String?] { ([project.mainCheckout] + project.worktrees).map(\.branch) }

    var body: some View {
        VStack(spacing: 0) {
            if !pullRequests.isEmpty {
                pullRequestCard.padding(.top, 20)
            }
        }
        .task(id: "\(project.path) \(shownPullRequests) \(branches)") { await loadPullRequests() }
    }

    private var pullRequestCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardHeader("Pull Requests", systemImage: "arrow.triangle.pull") {
                if content.pullRequests.count >= pullRequestLimit {
                    Button("Load More") { shownPullRequests += 10 }.buttonStyle(.link)
                }
            }
            ForEach(Array(pullRequests.enumerated()), id: \.element.id) { index, pullRequest in
                if index > 0 { Divider() }
                HStack(spacing: 12) {
                    IconBadge(systemImage: "arrow.triangle.pull", color: theme.success)
                    VStack(alignment: .leading, spacing: 2) {
                        Button("#\(pullRequest.number) \(pullRequest.title)") { NSWorkspace.shared.open(pullRequest.url) }
                            .buttonStyle(.link)
                            .lineLimit(1)
                        Text(pullRequest.author.login + " · " + pullRequest.headRefName).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(Age.text(of: pullRequest.createdAt)).font(.caption).foregroundStyle(.secondary)
                    if checkingOut == pullRequest.id {
                        ProgressView().controlSize(.small)
                    } else {
                        Button("Check Out") { checkOut(pullRequest) }
                            .disabled(checkingOut != nil)
                            .help("Fetch the pull request to the branch \(GitSync.pullRequestBranch(pullRequest.number)) and open it in a new worktree")
                    }
                }
            }
            if let pullRequestMessage {
                Text(pullRequestMessage).foregroundStyle(theme.danger).textSelection(.enabled)
            }
        }
        .card()
    }

    /// When GitHub does not answer, for example offline, the last pull requests stay.
    private func loadPullRequests() async {
        guard let all = await HomeFeed(runner: model.runner).openPullRequests(of: project.path, limit: pullRequestLimit) else { return }
        model.updateOverview(project.path) { $0.pullRequests = all }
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

/// **New Branch…** and the check outs of a project, as a row of the header of its page or of the overview of its only folder.
struct NewWorktreeButtons: View {
    @Environment(AppModel.self) private var model
    let project: Project
    /// The buttons that show, in their order.
    var items = PageSection.worktreeButtons.items

    var body: some View {
        let possible = model.newWorktreeModes(projectPath: project.path)
        let modes = items.compactMap { item in possible.first { $0.pageItem == item } }
        if !modes.isEmpty {
            HStack(spacing: 12) {
                ForEach(modes) { mode in
                    ActionCardButton(systemImage: mode.systemImage, title: mode.menuTitle, detail: mode.detail) {
                        model.newWorktreeRequest = NewWorktreeRequest(projectPath: project.path, mode: mode)
                    }
                }
            }
        }
    }
}

/// What a project of someone else is about: the start of its README file.
struct ProjectSummary: View {
    let project: Project
    @State private var summary: String?

    var body: some View {
        VStack {
            if let summary {
                Text(summary).lineLimit(3).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                    .help("From the README file of the project")
            }
        }
        .task(id: project.path) { summary = ProjectReadme.summary(in: project.path) }
    }
}
