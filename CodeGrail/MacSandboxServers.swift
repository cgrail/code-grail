import AppKit
import WebKit
import WorkspaceCore

/// The VS Code servers of the folders in a **Mac Sandbox**: one for each folder, because each has its own sandbox.
@MainActor
final class MacSandboxServers {
    private var processes: [String: Process] = [:]

    func isRunning(_ name: String) -> Bool { processes[name]?.isRunning == true }

    /// Starts the server of `sandbox` and returns its port.
    func start(_ sandbox: MacSandbox, shell: String, token: String, gitToken: String?, identity: GitIdentity?,
               editorSettings: [String: Any], onOutput: @escaping @Sendable (String) -> Void) throws -> Int {
        let (app, port) = try LocalEditorServer.appAndPort()
        processes[sandbox.name] = try LocalEditorServer.launch(
            "/usr/bin/env", sandbox.serverArguments(cli: LocalEditor.cliPath(appPath: app.path), port: port),
            environment: sandbox.serverEnvironment(shell: shell, token: token, gitToken: gitToken, identity: identity, editorSettings: editorSettings),
            folder: URL(fileURLWithPath: sandbox.target.path), onOutput: onOutput)
        return port
    }

    /// Ends the server of the sandbox `name` with its children.
    func stop(_ name: String) async {
        processes.removeValue(forKey: name)?.interrupt()
        await LocalEditor.stopAll(folder: MacSandbox.standardRoot + "/" + name, runner: ProcessRunner())
    }

    /// Ends the servers of all sandboxes, also when a crash of the app left them.
    func stopAll() async {
        processes.removeAll()
        await LocalEditor.stopAll(folder: MacSandbox.standardRoot, runner: ProcessRunner())
    }

    /// Deletes the data of a sandbox that does not run, with the VS Code state of its web view.
    func delete(_ sandbox: MacSandbox) async throws {
        try sandbox.deleteData()
        // This fails when the web view never opened, so there is nothing to delete.
        try? await WKWebsiteDataStore.remove(forIdentifier: MacSandbox.storageID(name: sandbox.name))
    }
}
