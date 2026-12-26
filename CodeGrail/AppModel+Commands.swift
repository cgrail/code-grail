import Foundation
import WorkspaceCore

/// The commands that each folder uses most. The shells of the app report each command that succeeds.
extension AppModel {
    func recordCommand(_ command: String, path: String) {
        commands.record(command, path: path)
        try? commands.save()
        // An install, a build or a generator can add commands, so do not wait for the next read.
        guard let target = terminalTarget(path: path) else { return }
        Task { await loadProjectActions(of: target) }
    }

    /// The commands that ran most in the folder in `path` and that work now.
    func topCommands(path: String) -> [String] {
        commands.top(path: path, groups: projectActions[path] ?? [])
    }

    /// The command buttons of the selected folder, the most used first. ⌥⌘1 to ⌥⌘5 run them.
    var selectedCommands: [FolderCommand] {
        selectedTarget.map { target in topCommands(path: target.path).map { command(line: $0, path: target.path) } } ?? []
    }

    /// The command of a line of `topCommands`, with its label from the project files.
    func command(line: String, path: String) -> FolderCommand {
        ProjectActions.command(line: line, groups: projectActions[path] ?? [])
    }

    /// Runs `command` of the selected folder, like a click on its button.
    func runSelectedCommand(_ command: FolderCommand) {
        guard let target = selectedTarget else { return }
        typeCommand(command, for: target)
    }

    /// Shows the terminal of `target` and types `command`. If the shell must not run it at once
    /// (`TerminalProfile.runs`), the user checks it and presses Return.
    func typeCommand(_ command: FolderCommand, for target: EditorTarget) {
        terminals.pickedViews[target.path] = .terminal
        terminals.type(command.line(root: target.path), for: target, default: defaultTerminal) { runs(command, in: $0, for: target) }
    }

    private func runs(_ command: FolderCommand, in profile: TerminalProfile, for target: EditorTarget) -> Bool {
        profile.runs(command, runtime: runtime(target), groups: projectActions[target.path] ?? [])
    }

    /// The end of the tooltip of a button that only types its command in a shell on the Mac.
    func macShellHelp(_ command: FolderCommand, for target: EditorTarget) -> String {
        runs(command, in: .mac(shell: ""), for: target) ? "" : " In a shell on the Mac, the button only types it: press Return to run it."
    }

    /// Reads the commands of the project files, like `package.json`, away from the main thread.
    func loadProjectActions(of target: EditorTarget) async {
        // The workspace folder has all projects as subfolders.
        guard target.path != workspaceTerminalTarget.path else { return }
        let runtime = runtime(target)
        let groups = await Task.detached {
            ProjectActions.groups(in: target.path, macOS: runtime != .container, followsLinks: target.kind == .group,
                                  missingTools: runtime.isOnMac ? ProjectActions.toolsMissingOnMac() : [])
        }.value
        if projectActions[target.path] != groups { projectActions[target.path] = groups }
    }

    func projectActionLayout(for target: EditorTarget) -> (buttons: [FolderCommand], menu: [ProjectActionGroup]) {
        ProjectActions.layout(projectActions[target.path] ?? [], used: topCommands(path: target.path))
    }

    /// `true` when the folder has a command that ran, or project files with commands.
    func hasCommands(path: String) -> Bool {
        !topCommands(path: path).isEmpty || !(projectActions[path] ?? []).isEmpty
    }
}
