import SwiftUI
import WorkspaceCore

/// The terminal of one running target. It stays alive while it is hidden.
struct TerminalLayer: View {
    @Environment(AppModel.self) private var model
    let path: String
    let isShown: Bool

    var body: some View {
        let terminals = model.terminals
        if terminals.endedPaths.contains(path) {
            if isShown {
                ContentUnavailableView {
                    Label("The Shell Ended", systemImage: "terminal")
                } actions: {
                    Button("Start a New Shell") { terminals.startAgain(path: path) }
                }
                .background(.background)
            }
        } else if isShown || terminals.hasTerminal(for: path), let target = model.snapshot?.target(withPath: path) {
            KeptAliveView(view: terminals.terminal(for: target), takesFocus: isShown)
                .opacity(isShown ? 1 : 0)
                .allowsHitTesting(isShown)
        }
    }
}

/// Switches the selected target between the overview, the editor and the terminal.
/// The network log is not always needed, so it opens from the View menu and the overview.
struct WorkViewPicker: View {
    @Environment(AppModel.self) private var model
    let path: String

    var body: some View {
        Picker("View", selection: Binding(
            get: { model.terminals.shownView(for: path, default: model.settings.defaultView) },
            set: { model.terminals.pickedViews[path] = $0 })) {
            ForEach([.overview] + WorkView.openable + [.history, .github], id: \.self) { Text($0.title).tag($0) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .help("Show an overview, VS Code, a terminal, the git history or the GitHub page of this worktree.")
    }
}

/// A question for Claude Code on the Mac, shown in a `CommandTerminalSheet`.
struct ClaudeQuestion: Identifiable {
    let id = UUID()
    let prompt: String
}

/// Runs one command on the Mac in a terminal, for example an install.
struct CommandTerminalSheet: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let message: String
    let command: String
    let done: () -> Void
    @State private var terminal: TerminalSurfaceView?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)
            Text(message).foregroundStyle(.secondary)
            if let terminal {
                KeptAliveView(view: terminal, takesFocus: true)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            HStack {
                Spacer()
                Button("Done") {
                    terminal?.close()
                    dismiss()
                    done()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding()
        .frame(width: 720, height: 460)
        .onAppear { terminal = TerminalSurfaceView(command: command) }
    }
}
