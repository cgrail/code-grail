import AppKit
import SwiftUI
import WorkspaceCore

/// The last commits of the branch in `path`. Git runs on the Mac, so the container need not run.
struct HistoryView: View {
    @Environment(AppModel.self) private var model
    let path: String
    @State private var commits: [Commit] = []
    @State private var message: String?

    var body: some View {
        Group {
            if let message {
                ContentUnavailableView("No History", systemImage: "clock.arrow.circlepath", description: Text(message))
            } else {
                List(commits) { CommitRow(commit: $0) }
            }
        }
        .background(.background)
        .readsHistory(of: path, runner: model.runner, into: $commits, message: $message)
    }
}

/// One commit with its branches and tags.
struct CommitRow: View {
    let commit: Commit

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(commit.subject).fontWeight(.medium).lineLimit(1)
                ForEach(commit.refs, id: \.self) { ref in
                    Text(ref)
                        .font(.caption)
                        .padding(.horizontal, 6).padding(.vertical, 1)
                        .background(.tint.opacity(0.15), in: Capsule())
                }
            }
            HStack(spacing: 6) {
                Text(commit.author)
                Text(commit.date, format: .relative(presentation: .named))
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
        .textSelection(.enabled)
        // The commit id is a detail, so it shows only on hover and in the context menu.
        .help("Commit \(commit.shortHash)")
        .contextMenu {
            Button("Copy Commit ID") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(commit.hash, forType: .string)
            }
        }
    }
}

extension View {
    /// Reads the last commits of the branch in `path` while the view shows.
    /// The container can commit at any time, so it reads them again every 5 seconds.
    func readsHistory(of path: String, runner: CommandRunner, into commits: Binding<[Commit]>,
                      message: Binding<String?>) -> some View {
        task(id: path) {
            while !Task.isCancelled {
                do {
                    commits.wrappedValue = try await GitHistory(runner: runner).commits(in: path)
                    message.wrappedValue = nil
                } catch {
                    message.wrappedValue = error.localizedDescription
                }
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }
}
