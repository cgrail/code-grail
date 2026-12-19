import SwiftUI
import WorkspaceCore

/// The commits of the branch in `path`, the files that the selected commit changed, and the diff of the selected file.
/// Git runs on the Mac, so the container need not run.
struct GitHistoryView: View {
    @Environment(AppModel.self) private var model
    let path: String
    @State private var commits: [Commit] = []
    @State private var message: String?
    @State private var selectedHash: Commit.ID?
    @State private var files: [ChangedFile] = []
    @State private var selectedFile: ChangedFile.ID?
    @State private var lines: [DiffLine]?
    @State private var diffMessage: String?

    var body: some View {
        // shortcut: fixed pane widths, because the AppKit split view draws over the toolbar. Make them resizable if people ask.
        HStack(spacing: 0) {
            Group {
                if let message {
                    ContentUnavailableView("No History", systemImage: "clock.arrow.circlepath", description: Text(message))
                } else {
                    List(commits, selection: $selectedHash) { CommitRow(commit: $0) }
                }
            }
            .frame(width: 280)
            Divider()
            List(files, selection: $selectedFile) { file in
                HStack {
                    Text(file.path).lineLimit(1).truncationMode(.head)
                        .help(file.oldPath.map { "Renamed from \($0)" } ?? file.path)
                    Spacer()
                    Text(file.status).font(.caption.monospaced()).foregroundStyle(.secondary)
                }
            }
            .frame(width: 200)
            Divider()
            DiffView(title: selectedFile ?? "", lines: lines, message: diffMessage)
                .frame(maxWidth: .infinity)
        }
        .background(.background)
        .readsHistory(of: path, runner: model.runner, into: $commits, message: $message)
        .onChange(of: commits) {
            if selectedHash == nil || !commits.contains(where: { $0.id == selectedHash }) { selectedHash = commits.first?.id }
        }
        .task(id: selectedHash) {
            files = []
            selectedFile = nil
            diffMessage = nil
            guard let selectedHash else { return }
            do {
                files = try await GitHistory(runner: model.runner).changedFiles(of: selectedHash, in: path)
                selectedFile = files.first?.id
            } catch {
                diffMessage = error.localizedDescription
            }
        }
        .task(id: [selectedHash, selectedFile]) {
            lines = nil
            guard let selectedHash, let file = files.first(where: { $0.id == selectedFile }) else { return }
            diffMessage = nil
            do {
                lines = try await GitHistory(runner: model.runner).diff(of: selectedHash, file: file, in: path)
            } catch {
                diffMessage = error.localizedDescription
            }
        }
    }
}
