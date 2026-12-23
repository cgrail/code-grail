import AppKit
import SwiftUI
import WorkspaceCore

/// The state of one worktree at a glance. The header has the branch, and a row with **Fetch**, **Push**, and the main branch card. **Update Automatically** is at the top right.
/// Below it, cards show for example the git history, the changed files and the container. The settings set their order and hide them.
/// A folder without a container has no network card. The only folder of a project also has the branches and the pull requests.
struct OverviewView: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    let target: EditorTarget
    @State private var connections: [NetworkConnection] = []
    @State private var historyMessage: String?
    /// `false` while the page shows the lists of the last time. **Reset** must not ask with an old list of files.
    @State private var isLoaded = false
    @State private var isSyncing = false

    private var content: OverviewContent { model.overviews[target.path] }
    private var project: Project? { model.snapshot?.projects.first { $0.path == target.projectPath } }
    /// The project when `target` is its only folder. The sidebar then has no page of the project, so its cards show here.
    private var mergedProject: Project? { project?.onlyFolder == nil ? nil : project }

    var body: some View {
        CardPage {
            VStack(spacing: 0) {
                header
                OverviewRows(available: availableCards, card: card)
            }
        }
        .readsHistory(of: target.path, runner: model.runner, into: model.overviewCommits(target.path), message: $historyMessage)
        .task(id: target.path) {
            // The container can commit or change files at any time.
            while !Task.isCancelled {
                if !isSyncing { await reloadChanges() }
                try? await Task.sleep(for: .seconds(5))
            }
        }
        .task(id: target.path) {
            while !Task.isCancelled {
                connections = await model.connections(path: target.path) ?? []
                try? await Task.sleep(for: .seconds(3))
            }
        }
    }

    private var availableCards: [PageItem] {
        PageSection.overviewCards.items.filter { item in
            switch item {
            // On the Mac, the app sees no network of the folder: the firewall is in the container.
            case .network: model.settings.usesContainer(target)
            case .branches, .pullRequests: mergedProject != nil
            default: true
            }
        }
    }

    @ViewBuilder
    private func card(_ item: PageItem) -> some View {
        switch item {
        case .history:
            HistoryCard(branch: target.branch, commits: content.commits, message: historyMessage, open: { hash in
                model.terminals.showGit(path: target.path, commit: hash)
            }, showAll: {
                model.terminals.showGit(path: target.path, commit: nil)
            })
        case .changedFiles:
            ChangesCard(files: content.files, mainStatus: content.mainStatus) { file in
                model.terminals.showGit(path: target.path, commit: WorkingChanges.id, file: file)
            }
        case .commands: CommandsCard(target: target)
        case .sandbox:
            SandboxCard(projectPath: target.projectPath, intro: "Where VS Code, the terminal and the agents of this folder run. The other folders stay.",
                        selected: model.settings.runtime(target),
                        projectRuntime: mergedProject == nil ? model.settings.runtime(projectPath: target.projectPath) : nil,
                        folderPath: target.path) { model.setRuntime($0, for: target) }
        case .container: ContainerCard(target: target)
        case .network:
            NetworkCard(connections: model.settings.containerSettings(projectPath: target.projectPath).firewallEnabled ? connections : nil) {
                model.terminals.showNetwork(path: target.path, default: model.defaultView(for: target.path))
            }
        case .branches: if let mergedProject { BranchesCard(project: mergedProject) }
        case .pullRequests: if let mergedProject { PullRequestsCard(project: mergedProject) }
        default: EmptyView()
        }
    }

    private func reloadChanges() async {
        let mainStatus = await model.gitSync.mainStatus(of: target)
        await model.refreshSync(of: target)
        let files = (try? await WorkingChanges(runner: model.runner).files(in: target.path)) ?? []
        model.updateOverview(target.path) {
            $0.mainStatus = mainStatus
            $0.files = files
        }
        isLoaded = true
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 16) {
                PageIcon(systemImage: target.kind == .mainCheckout ? "folder" : "arrow.triangle.branch")
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 12) {
                        Text(target.name).font(.largeTitle.weight(.bold)).lineLimit(1)
                        Label(target.branch ?? "detached", systemImage: "arrow.triangle.branch")
                            .foregroundStyle(.tint)
                            .padding(.horizontal, 4)
                            .chip(theme.accent)
                    }
                    FolderLine(path: target.path)
                    if let remote = project?.remote { RemoteLine(remote: remote) }
                    if let mergedProject, model.context(of: mergedProject) != nil { ProjectSummary(project: mergedProject) }
                }
                Spacer(minLength: 16)
                if target.branch != nil, model.settings.pageLayout[.updateAutomatically] { updateToggle.frame(maxWidth: 360, alignment: .trailing) }
            }
            // One row of actions under the name, so the header uses the full width.
            let buttons = model.settings.pageLayout.shownItems(in: .overviewButtons)
            if !buttons.isEmpty {
                HStack(spacing: 12) { ForEach(buttons, id: \.self) { button($0) } }
            }
            if let mergedProject {
                NewWorktreeButtons(project: mergedProject, items: model.settings.pageLayout.shownItems(in: .worktreeButtons))
            }
        }
        .padding(.horizontal, 4)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private func button(_ item: PageItem) -> some View {
        switch item {
        case .fetch: FetchButton(target: target) { await reloadChanges() }
        case .push: if target.branch != nil { PushButton(target: target) }
        case .mainBranch:
            if let mainStatus = content.mainStatus {
                MainSyncButtons(target: target, status: mainStatus, isSyncing: $isSyncing) { await reloadChanges() }
                    .disabled(!isLoaded)
            }
        case .folderSizes:
            ActionCardButton(systemImage: "square.grid.3x3.square", title: "Folder Sizes", detail: "See what uses the disk space") {
                model.folderSizesPath = target.path
            }
        case .openOnMac: OpenOnMacButton(target: target)
        default: EmptyView()
        }
    }

    private var updateToggle: some View {
        Toggle(isOn: Binding(
            get: { model.settings.updatesAutomatically(target.path) },
            set: { model.settings.setUpdatesAutomatically($0, path: target.path) })) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Update Automatically").font(.headline)
                Text("After each fetch, move the branch and its files to the newest commit of the remote. Only when there are no changed files and no own commits.")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .toggleStyle(.checkbox)
        .help("After each fetch, move the branch forward to its upstream branch when no file is changed and the branch has no own commits")
    }
}
