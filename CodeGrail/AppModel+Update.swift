import AppKit
import SwiftUI
import WorkspaceCore

extension AppModel {
    private var appUpdate: AppUpdate {
        AppUpdate(runner: runner, app: Bundle.main.bundleURL,
                  currentVersion: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
    }

    /// Looks for a new version at the start and every 6 hours, and downloads it.
    /// shortcut: it stops when a version is ready, so a still newer one comes only after the restart.
    func watchUpdates() {
        Task { [weak self] in
            while let self, self.readyUpdate == nil {
                // Without a network, the next check tries it again.
                self.readyUpdate = try? await self.appUpdate.prepare()
                try? await Task.sleep(for: .seconds(6 * 3600))
            }
        }
    }

    /// Replaces the app, quits it like ⌘Q and starts the new version.
    func installUpdate() {
        installsUpdate = true
        Task {
            do {
                try await appUpdate.install()
                try startAgainAfterQuit()
                NSApp.terminate(nil)
            } catch {
                installsUpdate = false
                errorMessage = "The update failed: \(error.localizedDescription)"
            }
        }
    }

    /// A shell waits until this app is gone, because `open` only shows an app that still runs.
    private func startAgainAfterQuit() throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", #"while kill -0 "$1" 2>/dev/null; do sleep 0.2; done; exec open "$2""#, "sh",
                             String(ProcessInfo.processInfo.processIdentifier), Bundle.main.bundlePath]
        try process.run()
    }
}

/// Shows at the top right of the window when a new version is ready.
struct UpdateButton: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let version = model.readyUpdate {
            Button { model.installUpdate() } label: {
                Label(model.installsUpdate ? "Updating…" : "Update and Restart", systemImage: "arrow.down.circle.fill")
            }
            .labelStyle(.titleAndIcon)
            .disabled(model.installsUpdate)
            .help("Install Code Grail \(version) and start it again. This ends the open terminals and stops the containers.")
        }
    }
}
