import AppKit
import SwiftUI
import WorkspaceCore

/// The branch of a folder in the sidebar, with its distance to the upstream branch.
struct SidebarBranch: View {
    @Environment(AppModel.self) private var model
    let target: EditorTarget

    var body: some View {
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
}

/// The right end of the row of a folder in the sidebar: its changed files, a bell, and the state of its editor.
struct SidebarStatus: View {
    @Environment(\.theme) private var theme
    @Environment(AppModel.self) private var model
    let target: EditorTarget

    var body: some View {
        HStack(spacing: 6) {
            if let count = model.changedFileCounts[target.path], let badge = WorkingChanges.badge(count: count) {
                Text(badge).font(.caption.weight(.medium)).monospacedDigit()
                    .padding(.horizontal, 6).padding(.vertical, 1)
                    .background(.secondary.opacity(0.15), in: Capsule())
                    .help("\(count) changed files are not committed")
            }
            if model.terminals.asksForAttention(path: target.path) || model.editorAttention.contains(target.path) {
                Image(systemName: "bell.badge.fill").foregroundStyle(theme.warning)
                    .help("Claude Code or another program in the terminal or VS Code waits for you")
            }
            statusDot
        }
    }

    @ViewBuilder
    private var statusDot: some View {
        switch model.sessions[target.path]?.state {
        case .starting:
            ProgressView().controlSize(.mini).help("Editor is starting")
        case .failed, .missingContainerTool, .missingTart, .macFirewallBlocks:
            Circle().fill(theme.danger).frame(width: 7, height: 7).help("Editor did not start")
        case .running, .none:
            EmptyView()
        }
    }
}

/// The actions of each folder in the context menu of its row in the sidebar.
struct SidebarFolderActions: View {
    @Environment(AppModel.self) private var model
    let target: EditorTarget

    var body: some View {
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
    }
}
