import Foundation

/// How a branch stands against the main branch of its project.
public struct MainStatus: Equatable, Sendable {
    /// The default branch of `origin`, for example `origin/main`.
    public let main: String
    public let sync: BranchSync
    /// The worktree has changes that are not committed.
    public let hasChanges: Bool

    public init(main: String, sync: BranchSync, hasChanges: Bool) {
        self.main = main
        self.sync = sync
        self.hasChanges = hasChanges
    }

    /// Why `action` cannot run now, or `nil` when it can. Changes that are not committed block all actions.
    public func blocker(for action: MainSyncAction) -> String? {
        if hasChanges { return "Commit the changes first." }
        switch action {
        case .update:
            if sync.ahead > 0 { return "The branch has own commits. Rebase, merge or reset it." }
            if sync.behind == 0 { return "The branch has all commits of \(main)." }
        case .rebase, .merge:
            if sync.ahead == 0 { return "The branch has no own commits. Update it." }
            if sync.behind == 0 { return "The branch has all commits of \(main)." }
        case .reset:
            if sync.ahead == 0 { return "The branch has no own commits. Update it." }
        }
        return nil
    }
}

/// A way to bring a branch up to date with the main branch.
public enum MainSyncAction: String, CaseIterable, Sendable {
    /// Moves the branch forward. Only for a branch without own commits.
    case update
    case rebase
    case merge
    /// Moves the branch to the main branch. The own commits leave the branch.
    case reset

    public func title(main: String) -> String {
        switch self {
        case .update: return "Update to \(main)"
        case .rebase: return "Rebase on \(main)"
        case .merge: return "Merge \(main)"
        case .reset: return "Reset to \(main)…"
        }
    }

    /// The git command, and the command that undoes it when it stops, for example on a conflict.
    func commands(main: String) -> (run: [String], abort: [String]?) {
        switch self {
        case .update: return (["merge", "--ff-only", main], nil)
        case .rebase: return (["rebase", main], ["rebase", "--abort"])
        case .merge: return (["merge", "--no-edit", main], ["merge", "--abort"])
        case .reset: return (["reset", "--hard", main], nil)
        }
    }
}

extension GitSync {
    /// The default branch of `origin` for the repository in `path`, for example `origin/main`.
    public func mainBranch(in path: String) async -> String {
        // `origin/HEAD` exists only in clones. shortcut: other repositories use `origin/main`; read the remote when that fails.
        let head = try? await runner.run("git", HostGit.arguments(in: path, ["symbolic-ref", "--short", "refs/remotes/origin/HEAD"]))
        let name = head?.output.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return head?.succeeded == true && !name.isEmpty ? name : "origin/main"
    }

    /// `nil` when git fails, for example when the main branch is not fetched.
    public func mainStatus(of target: EditorTarget) async -> MainStatus? {
        let main = await mainBranch(in: target.path)
        guard let sync = await status(of: target, against: main),
              let changes = try? await runner.run("git", HostGit.arguments(in: target.path, ["status", "--porcelain"])),
              changes.succeeded else { return nil }
        return MainStatus(main: main, sync: sync, hasChanges: !changes.output.isEmpty)
    }

    /// Runs `action` in the worktree. If git stops, for example on a conflict, it undoes the action,
    /// so that the worktree is as before, and throws the error of git.
    public func sync(_ target: EditorTarget, with main: String, _ action: MainSyncAction) async throws {
        let commands = action.commands(main: main)
        do {
            try await runner.runChecked("git", HostGit.arguments(in: target.path, commands.run))
        } catch {
            if let abort = commands.abort {
                _ = try? await runner.run("git", HostGit.arguments(in: target.path, abort))
            }
            throw error
        }
    }
}
