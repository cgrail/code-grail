import SwiftUI
import WorkspaceCore

/// The commits of the branch in `path`, the files that the selected commit changed, and the diff of the selected file.
/// The changes that are not committed show as the first row, with a form to commit them.
/// Git runs on the Mac, so the container need not run.
struct GitHistoryView: View {
    @Environment(AppModel.self) private var model
    let path: String
    @State private var commits: [Commit] = []
    @State private var message: String?
    @State private var workingFiles: [ChangedFile] = []
    @State private var selectedHash: Commit.ID?
    @State private var files: [ChangedFile] = []
    @State private var selectedFile: ChangedFile.ID?
    @State private var lines: [DiffLine]?
    @State private var diffMessage: String?
    @AppStorage(DiffView.whitespaceKey) private var showsWhitespace = true

    private var showsChanges: Bool { selectedHash == WorkingChanges.id }
    private var shownFiles: [ChangedFile] { showsChanges ? workingFiles : files }

    var body: some View {
        // shortcut: fixed pane widths, because the AppKit split view draws over the toolbar. Make them resizable if people ask.
        HStack(spacing: 0) {
            Group {
                if let message {
                    ContentUnavailableView("No History", systemImage: "clock.arrow.circlepath", description: Text(message))
                } else {
                    List(selection: $selectedHash) {
                        if !workingFiles.isEmpty {
                            ChangesRow(count: workingFiles.count).tag(WorkingChanges.id)
                        }
                        ForEach(commits) { CommitRow(commit: $0) }
                    }
                }
            }
            .frame(width: 280)
            Divider()
            List(shownFiles, selection: $selectedFile) { file in
                HStack {
                    Text(file.path).lineLimit(1).truncationMode(.head)
                        .help(file.oldPath.map { "Renamed from \($0)" } ?? file.path)
                    Spacer()
                    Text(file.status).font(.caption.monospaced()).foregroundStyle(.secondary)
                }
            }
            .frame(width: 200)
            Divider()
            VStack(spacing: 0) {
                if showsChanges {
                    CommitForm(path: path) { await reload() }.id(path)
                    Divider()
                }
                DiffView(title: selectedFile ?? "", lines: lines, message: diffMessage)
            }
            .frame(maxWidth: .infinity)
        }
        .background(.background)
        .readsHistory(of: path, runner: model.runner, into: $commits, message: $message)
        .task(id: path) {
            // The container can change files at any time.
            while !Task.isCancelled {
                workingFiles = (try? await WorkingChanges(runner: model.runner).files(in: path)) ?? []
                try? await Task.sleep(for: .seconds(5))
            }
        }
        .onChange(of: commits) { keepSelection() }
        .onChange(of: workingFiles) {
            keepSelection()
            if showsChanges, !workingFiles.contains(where: { $0.id == selectedFile }) { selectedFile = workingFiles.first?.id }
        }
        .task(id: selectedHash) {
            files = []
            selectedFile = showsChanges ? workingFiles.first?.id : nil
            diffMessage = nil
            guard let selectedHash, !showsChanges else { return }
            do {
                files = try await GitHistory(runner: model.runner).changedFiles(of: selectedHash, in: path)
                selectedFile = files.first?.id
            } catch {
                diffMessage = error.localizedDescription
            }
        }
        .task(id: [selectedHash, selectedFile, String(showsWhitespace)]) {
            lines = nil
            guard let selectedHash, let file = shownFiles.first(where: { $0.id == selectedFile }) else { return }
            diffMessage = nil
            repeat {
                do {
                    lines = showsChanges
                        ? try await WorkingChanges(runner: model.runner).diff(of: file, in: path, ignoresWhitespace: !showsWhitespace)
                        : try await GitHistory(runner: model.runner).diff(of: selectedHash, file: file, in: path, ignoresWhitespace: !showsWhitespace)
                } catch {
                    diffMessage = error.localizedDescription
                }
                // A commit does not change, but the file of the changes can.
                guard showsChanges else { return }
                try? await Task.sleep(for: .seconds(5))
            } while !Task.isCancelled
        }
    }

    /// Selects the first commit when the selected row is gone.
    private func keepSelection() {
        let exists = showsChanges ? !workingFiles.isEmpty : commits.contains(where: { $0.id == selectedHash })
        if selectedHash == nil || !exists { selectedHash = commits.first?.id }
    }

    /// Reads the history and the changes again after a commit, and selects the new commit.
    private func reload() async {
        commits = (try? await GitHistory(runner: model.runner).commits(in: path)) ?? commits
        workingFiles = (try? await WorkingChanges(runner: model.runner).files(in: path)) ?? []
        selectedHash = commits.first?.id
    }
}

/// The first row of the history: the changes that are not committed.
private struct ChangesRow: View {
    let count: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Changes").fontWeight(.medium)
            Text("^[\(count) file](inflect: true) not committed").font(.caption).foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}
