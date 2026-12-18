import SwiftUI
import WorkspaceCore

struct NewWorktreeSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var projectPath = ""
    @State private var branch = ""
    @State private var createBranch = true
    @State private var baseRef = "main"
    @State private var isWorking = false
    @State private var message: String?

    private var projects: [Project] { model.snapshot?.projects ?? [] }
    private var project: Project? { projects.first { $0.path == projectPath } }

    var body: some View {
        Form {
            Picker("Project", selection: $projectPath) {
                ForEach(projects) { project in
                    Text(project.name).tag(project.path)
                }
            }
            TextField("Branch", text: $branch, prompt: Text("feature1"))
            Toggle("Create a new branch", isOn: $createBranch)
            if createBranch {
                TextField("Start from", text: $baseRef, prompt: Text("main"))
            }
            if let project, !branch.isEmpty {
                LabeledContent("Folder") {
                    Text("worktrees/" + WorktreePlanner.folderName(project: project.name, branch: branch))
                        .foregroundStyle(.secondary)
                }
            }
            if let message {
                Text(message).foregroundStyle(.red).font(.callout)
            }
        }
        .formStyle(.grouped)
        .frame(width: 440)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Create") { create() }
                    .disabled(project == nil || branch.isEmpty || isWorking)
            }
        }
        .onAppear {
            if projectPath.isEmpty, let first = projects.first { projectPath = first.path }
        }
    }

    private func create() {
        guard let project else { return }
        isWorking = true
        message = nil
        Task {
            do {
                try await model.createWorktree(project: project, branch: branch,
                                               createBranch: createBranch, baseRef: createBranch ? baseRef : nil)
                dismiss()
            } catch {
                message = error.localizedDescription
            }
            isWorking = false
        }
    }
}
