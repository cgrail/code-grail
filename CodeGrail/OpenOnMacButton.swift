import AppKit
import SwiftUI
import WorkspaceCore

/// **Open on the Mac**: a menu with the apps on the Mac that can open the folder of `target`.
struct OpenOnMacButton: View {
    @Environment(AppModel.self) private var model
    let target: EditorTarget
    @State private var apps: [MacApp] = []

    var body: some View {
        Menu {
            ForEach(apps, id: \.self) { app in
                Button(app.title) { model.open(target, in: app) }
            }
        } label: {
            ActionCardLabel(systemImage: "macwindow", title: "Open on the Mac", detail: apps.map(\.title).formatted(.list(type: .or)))
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .actionCard()
        .disabled(apps.isEmpty)
        .help("Open the folder in an app on the Mac, outside the sandbox")
        .task(id: target.path) {
            apps = MacApp.available(for: target.path) { $0.appURL != nil }
        }
    }
}

private extension MacApp {
    /// The installed app, or `nil`.
    var appURL: URL? {
        bundleIDs.lazy.compactMap { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) }.first
    }
}

extension AppModel {
    /// Opens the folder of `target` in `app`, outside the sandbox.
    func open(_ target: EditorTarget, in app: MacApp) {
        Task {
            do {
                guard let appURL = app.appURL else {
                    return errorMessage = "\(app.title) is not installed."
                }
                let url = app == .terminal ? try terminalFile(path: target.path) : app.url(for: target.path)
                _ = try await NSWorkspace.shared.open([url], withApplicationAt: appURL, configuration: NSWorkspace.OpenConfiguration())
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    /// The file that starts the first shell of the Mac in Terminal: fish, or the login shell without fish.
    private func terminalFile(path: String) throws -> URL {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("CodeGrail-\(UUID().uuidString).command")
        try MacApp.terminalScript(path: path, shell: terminals.macShells.first ?? "/bin/zsh")
            .write(to: file, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: file.path)
        return file
    }
}
