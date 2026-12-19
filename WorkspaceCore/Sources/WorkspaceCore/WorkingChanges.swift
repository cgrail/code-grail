import Foundation

/// The changes in a worktree that are not committed: staged, not staged and new files.
/// Git runs on the Mac with the safe options of `HostGit`, so the hooks of the project do not run.
public struct WorkingChanges: Sendable {
    /// The id of the row of these changes in the history. Commit ids are hex, so no commit has it.
    public static let id = "changes"
    /// The most characters of the prompt to Claude. A long argument can fail to start the process.
    static let promptLimit = 60_000
    /// No tools and no MCP servers: the diff comes from the container and can hold instructions.
    static let claudeScript = AskClaude.findClaude
        + #"; exec claude -p --tools "" --strict-mcp-config --no-session-persistence "$1""#

    let runner: CommandRunner

    public init(runner: CommandRunner) {
        self.runner = runner
    }

    /// The files that differ from the last commit, and the new files that git does not ignore, with the status `?`.
    // shortcut: needs a first commit, because it compares with HEAD. Handle an empty project if people ask.
    public func files(in path: String) async throws -> [ChangedFile] {
        let tracked = try await git(path, ["diff", "HEAD"] + GitHistory.plainDiffOptions + ["--name-status", "-z"])
        return GitDiff.parseChangedFiles(tracked) + (try await newFiles(in: path))
            .map { ChangedFile(status: "?", path: $0, oldPath: nil) }
    }

    /// The diff of `file` against the last commit. A new file shows all its lines as added.
    /// With `ignoresWhitespace`, lines that differ only in spaces count as equal.
    public func diff(of file: ChangedFile, in path: String, ignoresWhitespace: Bool = false) async throws -> [DiffLine] {
        let options = GitHistory.plainDiffOptions + GitHistory.whitespaceOptions(ignoring: ignoresWhitespace)
        guard file.status == "?" else {
            return GitDiff.parse(try await git(path, ["diff", "HEAD"] + options
                + ["--"] + [file.oldPath, file.path].compactMap { $0 }))
        }
        let arguments = HostGit.arguments(in: path, ["diff", "--no-index"] + options
            + ["--", "/dev/null", file.path])
        let result = try await runner.run("git", arguments)
        // With --no-index, git ends with 1 when the files differ.
        guard result.status <= 1 else { throw CommandError(command: "git diff --no-index", result: result) }
        return GitDiff.parse(result.output)
    }

    /// Stages all changes and new files, and commits them with `message`.
    /// With an `identity`, the commit has the same author as the commits in the container.
    public func commit(message: String, identity: GitIdentity?, in path: String) async throws {
        _ = try await git(path, ["add", "--all"])
        let author = identity.map { ["-c", "user.name=" + $0.name, "-c", "user.email=" + $0.email] } ?? []
        _ = try await git(path, author + ["commit", "--quiet", "--message", message])
    }

    /// Asks Claude Code on the Mac for a commit message for the changes.
    public func suggestMessage(in path: String) async throws -> String {
        let diff = try await git(path, ["diff", "HEAD"] + GitHistory.plainDiffOptions)
        let prompt = Self.prompt(diff: diff, newFiles: try await newFiles(in: path))
        let result = try await runner.runChecked("sh", ["-c", Self.claudeScript, "sh", prompt])
        return result.output.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func prompt(diff: String, newFiles: [String]) -> String {
        var lines = [
            "Write a git commit message for the changes below. Answer with the message only, without quotes or a code block.",
            "The first line is an imperative subject of about 60 characters, without a prefix like \"feat:\".",
            "Add a body after an empty line only when the reason for the change is not clear from the diff.",
        ]
        if !newFiles.isEmpty {
            lines.append("\nNew files:\n" + newFiles.joined(separator: "\n"))
        }
        lines.append("\nDiff:\n" + diff)
        return String(lines.joined(separator: "\n").prefix(promptLimit))
    }

    private func newFiles(in path: String) async throws -> [String] {
        try await git(path, ["ls-files", "--others", "--exclude-standard", "-z"])
            .split(separator: "\0").map(String.init)
    }

    private func git(_ path: String, _ command: [String]) async throws -> String {
        try await runner.runChecked("git", HostGit.arguments(in: path, command)).output
    }
}
