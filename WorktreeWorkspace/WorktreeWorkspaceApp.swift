import AppKit
import SwiftUI

@main
struct WorktreeWorkspaceApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = AppModel()

    var body: some Scene {
        Window("Worktree Workspace", id: "main") {
            ContentView()
                .environment(model)
                .onAppear { appDelegate.model = model }
        }
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(before: .help) {
                Button("Ask Claude…") { model.askClaude(problem: nil) }
            }
            CommandGroup(after: .appSettings) {
                Button("Check Requirements…") {
                    model.showsPrerequisites = true
                    Task { await model.checkPrerequisites() }
                }
            }
        }

        Settings {
            SettingsView()
                .environment(model)
        }
    }
}

/// Stops all editor containers before the app quits.
final class AppDelegate: NSObject, NSApplicationDelegate {
    var model: AppModel?

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let model else { return .terminateNow }
        Task { @MainActor in
            await model.stopAllEditors()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
