import Foundation
import Observation
import WorkspaceCore

/// The terminals of the projects and worktrees, and which view each one shows.
/// A terminal stays alive when the user switches to another target or to the editor.
@MainActor
@Observable
final class TerminalStore {
    /// The view that the user picked for a target, by path. Other targets show the default view.
    var pickedViews: [String: WorkView] = [:]
    /// The view that the back button of the network log or the git history returns to, by path.
    private var viewsBefore: [String: WorkView] = [:]
    /// Targets whose shell ended. They show a button that starts a new shell.
    private(set) var endedPaths: Set<String> = []
    @ObservationIgnored private var terminals: [String: TerminalSurfaceView] = [:]

    func shownView(for path: String, default defaultView: WorkView?) -> WorkView {
        pickedViews[path] ?? defaultView ?? .editor
    }

    /// Shows a view that is not in the view picker, for example `.network`. Back returns to the view before.
    func show(_ view: WorkView, path: String, default defaultView: WorkView?) {
        let current = shownView(for: path, default: defaultView)
        if !current.hasBack { viewsBefore[path] = current }
        pickedViews[path] = view
    }

    func goBack(path: String) {
        pickedViews[path] = viewsBefore.removeValue(forKey: path)
    }

    func hasTerminal(for path: String) -> Bool { terminals[path] != nil }

    /// The terminal of `target`. The first call starts fish in its container.
    func terminal(for target: EditorTarget) -> TerminalSurfaceView {
        if let terminal = terminals[target.path] { return terminal }
        let terminal = TerminalSurfaceView(command: TerminalCommand.containerShell(for: target))
        terminal.onClose = { [weak self] in
            self?.remove(path: target.path)
            self?.endedPaths.insert(target.path)
        }
        terminals[target.path] = terminal
        return terminal
    }

    func startAgain(path: String) {
        endedPaths.remove(path)
    }

    /// Ends the terminal of `path`, for example because its container stops.
    func remove(path: String) {
        terminals[path]?.close()
        terminals[path] = nil
        endedPaths.remove(path)
    }
}

extension WorkView {
    /// The views that `TerminalStore.show` opens. They have a back button.
    var hasBack: Bool { self == .network || self == .history }
}
