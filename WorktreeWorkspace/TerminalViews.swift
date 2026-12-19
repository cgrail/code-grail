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

/// Switches the selected target between the editor and the terminal.
struct WorkViewPicker: View {
    @Environment(AppModel.self) private var model
    let path: String

    var body: some View {
        Picker("View", selection: Binding(
            get: { model.terminals.shownView(for: path, default: model.settings.defaultView) },
            set: { model.terminals.pickedViews[path] = $0 })) {
            ForEach(WorkView.allCases, id: \.self) { Text($0.title).tag($0) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .help("Show VS Code or a terminal. Both run in the container of this worktree.")
    }
}

/// Runs the Git LFS install on the Mac in a terminal, then checks out the files of the clone.
struct InstallGitLFSSheet: View {
    @Environment(\.dismiss) private var dismiss
    let clonePath: String
    let done: () -> Void
    @State private var terminal: TerminalSurfaceView?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Install Git LFS").font(.headline)
            Text("The terminal runs \"brew install git-lfs\" on your Mac, then checks out the files in \(clonePath).")
                .foregroundStyle(.secondary)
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
        .onAppear {
            terminal = TerminalSurfaceView(command: TerminalCommand.installGitLFS(checkingOut: clonePath))
        }
    }
}
