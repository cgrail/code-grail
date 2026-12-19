import SwiftUI
import WorkspaceCore

/// A message field that commits all changes of the worktree in `path`, and asks Claude Code for a message.
struct CommitForm: View {
    @Environment(AppModel.self) private var model
    let path: String
    let onCommit: () async -> Void
    @State private var message = ""
    @State private var isWorking = false
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Commit message", text: $message, axis: .vertical)
                .lineLimit(3...8)
                .textFieldStyle(.roundedBorder)
            HStack {
                Button("Write with Claude", systemImage: "sparkles") { work(suggest) }
                    .help("Claude Code on the Mac writes a message from the diff")
                Spacer()
                if isWorking { ProgressView().controlSize(.small) }
                Button("Commit") { work(commit) }
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .help("Stage all changes and new files, and commit them")
            }
            .disabled(isWorking)
            if let error {
                Text(error).foregroundStyle(.red).textSelection(.enabled)
            }
        }
        .padding(12)
    }

    private func work(_ action: @escaping () async throws -> Void) {
        isWorking = true
        error = nil
        Task {
            do { try await action() } catch { self.error = error.localizedDescription }
            isWorking = false
        }
    }

    private func suggest() async throws {
        message = try await WorkingChanges(runner: model.runner).suggestMessage(in: path)
    }

    private func commit() async throws {
        try await WorkingChanges(runner: model.runner).commit(message: message, identity: await model.gitIdentity(), in: path)
        message = ""
        await onCommit()
    }
}
