import AppKit
import SwiftUI
import WorkspaceCore

/// The start page: the newest branches and pull requests of all projects, the newest GitHub projects that are
/// not cloned, and the last commits of each project.
struct HomeView: View {
    @Environment(AppModel.self) private var model
    @State private var commits: [String: [Commit]] = [:]
    @State private var changes: [RecentChange] = []
    @State private var repositories: [GitHubRepository] = []
    @State private var cloningID: GitHubRepository.ID?
    @State private var cloneMessage: String?
    @State private var isRefreshing = false
    /// Counts the clicks on Refresh, so that the page reads its lists again.
    @State private var reloads = 0

    var body: some View {
        let projects = model.snapshot?.projects ?? []
        TimelineView(.periodic(from: .now, by: 30)) { context in
            Form {
                Section {
                    LabeledContent("Fetch all projects, and move each branch without own commits forward to its upstream branch.") {
                        if isRefreshing { ProgressView().controlSize(.small) }
                        Button("Refresh", systemImage: "arrow.clockwise") {
                            isRefreshing = true
                            Task {
                                await model.fetchAll(updatesBranches: true)
                                reloads += 1
                                isRefreshing = false
                            }
                        }
                        .disabled(isRefreshing)
                    }
                } header: {
                    Text("Home").font(.title.weight(.semibold))
                }
                Section("Recent Branches and Pull Requests") {
                    if changes.isEmpty {
                        Text("No branches or pull requests yet.").foregroundStyle(.secondary)
                    }
                    ForEach(changes) { change in
                        LabeledContent {
                            Text(Age.text(of: change.date, now: context.date))
                        } label: {
                            changeLabel(change)
                        }
                    }
                }
                gitHubSection(projects: projects, now: context.date)
                ForEach(projects) { project in
                    Section {
                        ForEach(commits[project.path] ?? []) { commit in
                            LabeledContent {
                                Text(Age.text(of: commit.date, now: context.date))
                            } label: {
                                Text(commit.subject).lineLimit(1)
                                Text(commit.author)
                            }
                        }
                    } header: {
                        HStack {
                            Text(project.name)
                            Spacer()
                            Button("Open") { model.selectedPath = WorkspaceSnapshot.selection(ofProject: project.path) }
                        }
                    }
                }
            }
            .formStyle(.grouped)
        }
        .background(.background)
        .task(id: projects.map(\.path) + [String(reloads)]) {
            while !Task.isCancelled {
                let feed = HomeFeed(runner: model.runner)
                var all: [RecentChange] = []
                for project in projects {
                    commits[project.path] = await feed.commits(of: project.path)
                    all += await feed.branches(of: project.path) + feed.pullRequests(of: project.path)
                }
                changes = HomeFeed.newest(all)
                // Without the GitHub CLI or its sign-in, the page has no GitHub projects.
                repositories = (try? await model.gitHub.recentRepositories()) ?? []
                // Each project asks GitHub for its pull requests, so read less often than the history.
                try? await Task.sleep(for: .seconds(120))
            }
        }
    }

    /// The 3 newest GitHub projects that the account made or worked on, and that are not cloned.
    @ViewBuilder
    private func gitHubSection(projects: [Project], now: Date) -> some View {
        let shown = model.workspaceRootPath.map {
            GitHubProjects.newest(repositories, notIn: projects.map(\.path), rootPath: $0)
        } ?? []
        if !shown.isEmpty {
            Section("Projects on GitHub") {
                ForEach(shown) { repository in
                    LabeledContent {
                        if let pushedAt = repository.pushedAt { Text(Age.text(of: pushedAt, now: now)) }
                        if cloningID == repository.id {
                            ProgressView().controlSize(.small)
                        } else {
                            Button("Clone") { clone(repository) }
                                .disabled(cloningID != nil)
                                .help("Clone the project into the workspace folder and open it")
                        }
                    } label: {
                        Label(repository.nameWithOwner, systemImage: repository.isPrivate ? "lock" : "book.closed")
                        Text(cloningID == repository.id ? model.cloneLog.lastLine : repository.description ?? "")
                            .lineLimit(1)
                    }
                }
                if let cloneMessage {
                    Text(cloneMessage).foregroundStyle(.red).textSelection(.enabled)
                }
            }
        }
    }

    private func clone(_ repository: GitHubRepository) {
        cloningID = repository.id
        cloneMessage = nil
        Task {
            do {
                try await model.cloneProject(repository)
            } catch {
                cloneMessage = error.localizedDescription
            }
            cloningID = nil
        }
    }

    @ViewBuilder
    private func changeLabel(_ change: RecentChange) -> some View {
        let project = (change.projectPath as NSString).lastPathComponent
        switch change.kind {
        case .branch:
            Label(change.title, systemImage: "arrow.triangle.branch")
            Text(project)
        case .pullRequest(let number, let url):
            Button {
                NSWorkspace.shared.open(url)
            } label: {
                Label("#\(number) \(change.title)", systemImage: "arrow.triangle.pull")
            }
            .buttonStyle(.link)
            Text(project)
        }
    }
}
