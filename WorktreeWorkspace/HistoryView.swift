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
                List(commits) { commit in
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
                            Text(commit.shortHash).monospaced()
                            Text(commit.author)
                            Text(commit.date, format: .relative(presentation: .named))
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                    .textSelection(.enabled)
                }
            }
        }
        .background(.background)
        .task(id: path) {
            // The container can commit at any time, so read the history again while it shows.
            while !Task.isCancelled {
                do {
                    commits = try await GitHistory(runner: model.runner).commits(in: path)
                    message = nil
                } catch {
                    message = error.localizedDescription
                }
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }
}
