import AppKit
import SwiftUI
import WorkspaceCore

struct ContentView: View {
    @Environment(AppModel.self) private var model
    @State private var showsNewWorktree = false

    var body: some View {
        @Bindable var model = model
        NavigationSplitView {
            SidebarView()
                .navigationSplitViewColumnWidth(min: 220, ideal: 260, max: 400)
        } detail: {
            EditorArea()
        }
        .toolbar {
            ToolbarItemGroup {
                Button {
                    showsNewWorktree = true
                } label: {
                    Label("New Worktree", systemImage: "plus")
                }
                .disabled(model.snapshot?.projects.isEmpty ?? true)
                .help("Create a worktree in the worktrees folder")

                Button {
                    if let target = model.selectedTarget {
                        Task { await model.push(target) }
                    }
                } label: {
                    Label("Push", systemImage: "arrow.up.circle")
                }
                .disabled(model.selectedTarget?.branch == nil || model.pushingPath != nil)
                .help("Push the branch of the selected folder from the Mac")

                Button {
                    Task { await model.refresh() }
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .help("Read the projects and worktrees again")
            }
        }
        .sheet(isPresented: $showsNewWorktree) {
            NewWorktreeSheet()
        }
        .alert("Error", isPresented: Binding(get: { model.errorMessage != nil },
                                             set: { if !$0 { model.errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.errorMessage ?? "")
        }
        .alert("Push Finished", isPresented: Binding(get: { model.pushReport != nil },
                                                     set: { if !$0 { model.pushReport = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.pushReport ?? "")
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await model.refresh() }
        }
        .frame(minWidth: 900, minHeight: 560)
    }
}

/// Shows the editor of the selected target. All running editors stay in the view tree,
/// so a switch does not reload them.
struct EditorArea: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ZStack {
            ForEach(runningEditors, id: \.path) { editor in
                let isSelected = editor.path == model.selectedPath
                EditorWebViewRepresentable(webView: model.webViews.webView(path: editor.path, url: editor.url))
                    .opacity(isSelected ? 1 : 0)
                    .allowsHitTesting(isSelected)
            }
            overlay
        }
    }

    private var runningEditors: [(path: String, url: URL)] {
        model.sessions.compactMap { path, session in
            if case .running(let url) = session.state { return (path, url) }
            return nil
        }
        .sorted { $0.path < $1.path }
    }

    @ViewBuilder
    private var overlay: some View {
        if model.settings.workspaceRootPath == nil {
            ContentUnavailableView {
                Label("No Workspace", systemImage: "folder")
            } description: {
                Text("Select the folder that holds your projects and the worktrees folder.")
            } actions: {
                Button("Select Workspace Folder…") { model.chooseWorkspaceRoot() }
            }
        } else if model.snapshot?.projects.isEmpty == true {
            ContentUnavailableView {
                Label("No Projects", systemImage: "folder.badge.questionmark")
            } description: {
                Text("A project is a folder with a .git folder. Select the folder that holds your projects.")
            } actions: {
                Button("Select Workspace Folder…") { model.chooseWorkspaceRoot() }
            }
        } else if let target = model.selectedTarget {
            switch model.sessions[target.path]?.state {
            case .starting(let message):
                VStack(spacing: 12) {
                    ProgressView()
                    Text(message).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.background)
            case .failed(let message):
                ContentUnavailableView {
                    Label("The Editor Did Not Start", systemImage: "exclamationmark.triangle")
                } description: {
                    ScrollView {
                        Text(message).font(.callout.monospaced()).textSelection(.enabled)
                    }
                    .frame(maxHeight: 240)
                } actions: {
                    Button("Try Again") { model.restartEditor(for: target) }
                }
                .background(.background)
            case .running, .none:
                EmptyView()
            }
        } else {
            ContentUnavailableView("Select a Project or Worktree", systemImage: "sidebar.left")
        }
    }
}
