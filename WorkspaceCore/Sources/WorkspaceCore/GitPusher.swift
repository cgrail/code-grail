import Foundation

public enum PushError: Error, Equatable, LocalizedError {
    case detachedHead
    case noRemote

    public var errorDescription: String? {
        switch self {
        case .detachedHead: return "The folder has no branch. Check out a branch, then push again."
        case .noRemote: return "The project has no remote. Add a remote, then push again."
        }
    }
}

/// Pushes the branch of an editor target from the Mac. The containers have no keys to push.
public struct GitPusher: Sendable {
    /// The remote that a branch with no upstream goes to, when the project has it.
    public static let preferredRemote = "origin"

    private let runner: CommandRunner

    public init(runner: CommandRunner) {
        self.runner = runner
    }

    /// Pushes the branch of `target`. A branch with no upstream goes to a branch with the same name
    /// on `origin`, or on the first remote, and gets that branch as its upstream.
    /// - Returns: the output of git, for example the pushed commit range.
    @discardableResult
    public func push(_ target: EditorTarget) async throws -> String {
        guard let branch = target.branch else { throw PushError.detachedHead }
        let git = ["-C", target.path]

        let upstream = try await runner.run("git", git + ["rev-parse", "--abbrev-ref", "--symbolic-full-name", "@{u}"])
        let arguments: [String]
        if upstream.succeeded {
            arguments = git + ["push"]
        } else {
            let remotes = try await runner.runChecked("git", git + ["remote"]).output
                .split(whereSeparator: \.isNewline)
                .map(String.init)
            guard let remote = remotes.contains(Self.preferredRemote) ? Self.preferredRemote : remotes.first else {
                throw PushError.noRemote
            }
            arguments = git + ["push", "--set-upstream", remote, branch]
        }

        // Git writes the push report to the error output.
        let result = try await runner.runChecked("git", arguments)
        return (result.errorOutput + result.output).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
