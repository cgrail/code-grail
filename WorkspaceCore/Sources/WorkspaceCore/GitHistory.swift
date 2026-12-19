import Foundation

/// One commit in the history of a branch.
public struct Commit: Equatable, Identifiable, Sendable {
    public let hash: String
    public let shortHash: String
    public let author: String
    public let date: Date
    public let subject: String
    /// Branches and tags that point to the commit, for example `origin/main`.
    public let refs: [String]

    public var id: String { hash }
}

/// Reads the history of a worktree with git on the Mac.
public struct GitHistory: Sendable {
    let runner: CommandRunner
    /// Unit separator: commit subjects cannot hold it.
    static let separator = "\u{1f}"

    public init(runner: CommandRunner) {
        self.runner = runner
    }

    /// The last `limit` commits of `revision` in `path`, the newest first.
    public func commits(in path: String, limit: Int = 200, of revision: String = "HEAD") async throws -> [Commit] {
        let format = ["%H", "%h", "%an", "%at", "%s", "%D"].joined(separator: Self.separator)
        let result = try await runner.runChecked("git", HostGit.arguments(in: path, [
            "log", "--max-count=\(limit)", "--format=" + format, revision]))
        return Self.parse(result.output)
    }

    static func parse(_ output: String) -> [Commit] {
        output.split(separator: "\n").compactMap { line in
            let fields = line.components(separatedBy: separator)
            guard fields.count == 6, let seconds = TimeInterval(fields[3]) else { return nil }
            let refs = fields[5].components(separatedBy: ", ")
                .map { $0.replacingOccurrences(of: "HEAD -> ", with: "").replacingOccurrences(of: "tag: ", with: "") }
                .filter { !$0.isEmpty && $0 != "HEAD" }
            return Commit(hash: fields[0], shortHash: fields[1], author: fields[2],
                          date: Date(timeIntervalSince1970: seconds), subject: fields[4], refs: refs)
        }
    }
}
