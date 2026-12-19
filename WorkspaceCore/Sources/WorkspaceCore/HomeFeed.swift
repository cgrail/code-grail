import Foundation

/// A branch or a pull request of a project on the home page.
public struct RecentChange: Equatable, Identifiable, Sendable {
    public enum Kind: Equatable, Sendable {
        case branch
        case pullRequest(number: Int, url: URL)
    }

    public let projectPath: String
    /// The branch name without `origin/`, or the title of the pull request.
    public let title: String
    /// For a branch the time of its last commit, because git does not keep the time it was made.
    public let date: Date
    public let kind: Kind

    public init(projectPath: String, title: String, date: Date, kind: Kind) {
        self.projectPath = projectPath
        self.title = title
        self.date = date
        self.kind = kind
    }

    public var id: String { "\(projectPath) \(kind) \(title)" }
}

/// The age of a time in words, for example "just now", "5 minutes ago" or "yesterday".
public enum Age {
    public static func text(of date: Date, now: Date = .now) -> String {
        if now.timeIntervalSince(date) < 60 { return "just now" }
        return date.formatted(.relative(presentation: .named))
    }
}

/// What the home page shows for each project: the last commits of the main branch,
/// the newest branches and the open pull requests.
public struct HomeFeed: Sendable {
    let runner: CommandRunner

    public init(runner: CommandRunner) {
        self.runner = runner
    }

    /// The last commits of the main branch. Without the main branch of `origin`, the last commits of HEAD.
    public func commits(of projectPath: String, limit: Int = 3) async -> [Commit] {
        let history = GitHistory(runner: runner)
        let main = await GitSync(runner: runner).mainBranch(in: projectPath)
        if let commits = try? await history.commits(in: projectPath, limit: limit, of: main) { return commits }
        return (try? await history.commits(in: projectPath, limit: limit)) ?? []
    }

    /// The branches of `origin` with the newest last commits, without the main branch.
    public func branches(of projectPath: String, limit: Int = 5) async -> [RecentChange] {
        let main = await GitSync(runner: runner).mainBranch(in: projectPath)
        let format = "%(refname:short)" + GitHistory.separator + "%(creatordate:unix)"
        guard let result = try? await runner.run("git", HostGit.arguments(in: projectPath, [
            "for-each-ref", "--sort=-creatordate", "--count=\(limit + 2)", "--format=" + format, "refs/remotes/origin"])),
              result.succeeded else { return [] }
        let changes = result.output.split(separator: "\n").compactMap { line -> RecentChange? in
            let fields = line.components(separatedBy: GitHistory.separator)
            // `origin/HEAD` shows as `origin`.
            guard fields.count == 2, fields[0].hasPrefix("origin/"), fields[0] != main,
                  let seconds = TimeInterval(fields[1]) else { return nil }
            return RecentChange(projectPath: projectPath, title: String(fields[0].dropFirst("origin/".count)),
                                date: Date(timeIntervalSince1970: seconds), kind: .branch)
        }
        return Array(changes.prefix(limit))
    }

    /// The newest open pull requests on GitHub. Empty when the project is not on GitHub
    /// or the GitHub CLI is missing or not signed in.
    public func pullRequests(of projectPath: String, limit: Int = 5) async -> [RecentChange] {
        struct PullRequest: Decodable {
            let number: Int
            let title: String
            let createdAt: Date
            let url: URL
        }
        guard let remote = try? await runner.run("git", HostGit.arguments(in: projectPath, ["config", "--get", "remote.origin.url"])),
              let repository = Self.gitHubRepository(remoteURL: remote.output),
              let result = try? await runner.run(GitHubProjects.tool, [
                "pr", "list", "--repo", repository, "--limit", String(limit), "--json", "number,title,createdAt,url"]),
              result.succeeded else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let pullRequests = (try? decoder.decode([PullRequest].self, from: Data(result.output.utf8))) ?? []
        return pullRequests.map {
            RecentChange(projectPath: projectPath, title: $0.title, date: $0.createdAt,
                         kind: .pullRequest(number: $0.number, url: $0.url))
        }
    }

    /// The newest `limit` changes of all projects.
    public static func newest(_ changes: [RecentChange], limit: Int = 10) -> [RecentChange] {
        Array(changes.sorted { $0.date > $1.date }.prefix(limit))
    }

    /// `owner/name` of a GitHub remote address, for HTTPS and SSH. `nil` for other hosts.
    static func gitHubRepository(remoteURL: String) -> String? {
        let url = remoteURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let host = url.range(of: "github.com") else { return nil }
        var path = url[host.upperBound...].dropFirst() // the `/` or `:` after the host
        if path.hasSuffix(".git") { path = path.dropLast(4) }
        let parts = path.split(separator: "/")
        return parts.count == 2 ? parts.joined(separator: "/") : nil
    }
}
