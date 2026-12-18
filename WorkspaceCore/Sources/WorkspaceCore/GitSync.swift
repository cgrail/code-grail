import Foundation

/// How far a branch is from its upstream branch.
public struct BranchSync: Equatable, Sendable {
    public let ahead: Int
    public let behind: Int

    public init(ahead: Int, behind: Int) {
        self.ahead = ahead
        self.behind = behind
    }

    /// For example `↓3 ↑1`. Empty when the branch is up to date.
    public var label: String {
        [behind > 0 ? "↓\(behind)" : nil, ahead > 0 ? "↑\(ahead)" : nil]
            .compactMap { $0 }
            .joined(separator: " ")
    }
}

/// Fetches, compares and updates branches with git on the Mac.
public struct GitSync: Sendable {
    let runner: CommandRunner

    public init(runner: CommandRunner) {
        self.runner = runner
    }

    /// Signs in to GitHub over HTTPS with the sign-in of the GitHub CLI, like `gh repo clone` does.
    /// Only `gh` gives the password: other credential helpers do not run.
    static let gitHubSignIn = ["-c", "credential.helper=", "-c", "credential.helper=!gh auth git-credential"]

    /// Fetches all remotes of a project. All worktrees of the project share the fetched branches.
    public func fetch(projectPath: String) async throws {
        try await runner.runChecked("git", HostGit.arguments(in: projectPath, Self.gitHubSignIn + ["fetch", "--all", "--prune", "--quiet"]))
    }

    /// `nil` when the branch has no upstream branch or git fails.
    public func status(of target: EditorTarget) async -> BranchSync? {
        let arguments = HostGit.arguments(in: target.path, ["rev-list", "--left-right", "--count", "HEAD...@{upstream}"])
        guard let result = try? await runner.run("git", arguments), result.succeeded else { return nil }
        let counts = result.output.split(whereSeparator: \.isWhitespace).compactMap { Int($0) }
        guard counts.count == 2 else { return nil }
        return BranchSync(ahead: counts[0], behind: counts[1])
    }

    /// Moves the branch to its upstream branch. Git refuses when the branches went apart
    /// or when changes that are not committed are in the way.
    public func update(_ target: EditorTarget) async throws {
        try await runner.runChecked("git", HostGit.arguments(in: target.path, ["merge", "--ff-only", "@{upstream}"]))
    }
}
