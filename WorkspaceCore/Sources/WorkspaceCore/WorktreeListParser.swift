import Foundation

/// One entry of `git worktree list --porcelain`.
public struct WorktreeEntry: Equatable, Sendable {
    public let path: String
    /// Branch name without `refs/heads/`, or `nil` when the HEAD is detached or the entry is bare.
    public let branch: String?
    public let isBare: Bool

    public init(path: String, branch: String?, isBare: Bool = false) {
        self.path = path
        self.branch = branch
        self.isBare = isBare
    }
}

public enum WorktreeListParser {
    /// Parses the output of `git worktree list --porcelain`.
    /// The first entry is always the main checkout.
    public static func parse(_ output: String) -> [WorktreeEntry] {
        var entries: [WorktreeEntry] = []
        var path: String?
        var branch: String?
        var isBare = false

        func flush() {
            if let path {
                entries.append(WorktreeEntry(path: path, branch: branch, isBare: isBare))
            }
            path = nil
            branch = nil
            isBare = false
        }

        for rawLine in output.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = String(rawLine)
            if line.isEmpty {
                flush()
            } else if line.hasPrefix("worktree ") {
                flush()
                path = String(line.dropFirst("worktree ".count))
            } else if line.hasPrefix("branch ") {
                let ref = String(line.dropFirst("branch ".count))
                branch = ref.hasPrefix("refs/heads/") ? String(ref.dropFirst("refs/heads/".count)) : ref
            } else if line == "bare" {
                isBare = true
            }
        }
        flush()
        return entries
    }
}
