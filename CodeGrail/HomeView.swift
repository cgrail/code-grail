import AppKit
import SwiftUI
import WorkspaceCore

/// The start page: the newest branches and pull requests of all projects, and the last commits of each project.
struct HomeView: View {
    @Environment(AppModel.self) private var model
    @State private var commits: [String: [Commit]] = [:]
    @State private var changes: [RecentChange] = []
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
                // Each project asks GitHub for its pull requests, so read less often than the history.
                try? await Task.sleep(for: .seconds(120))
            }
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
