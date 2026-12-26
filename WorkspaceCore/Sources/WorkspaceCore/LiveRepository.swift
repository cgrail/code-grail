import Foundation

/// A GitHub repository with its newest pull requests and commits, for the **Live Map** of **Home**.
public struct LiveRepository: Codable, Equatable, Identifiable, Sendable {
    public struct Person: Codable, Hashable, Sendable {
        /// The login, or the name of a commit author without a GitHub account.
        public let name: String
        public let avatar: URL?
    }

    public struct Commit: Codable, Equatable, Sendable {
        public let oid: String
        public let title: String
        public let body: String
        public let date: Date
        public let additions: Int
        public let deletions: Int
        /// `nil` when GitHub does not count the files, for example in a very large commit.
        public let files: Int?
        public let url: URL
        public let author: Person
    }

    public struct PullRequest: Codable, Equatable, Sendable {
        public let number: Int
        public let title: String
        public let body: String
        public let url: URL
        public let isOpen: Bool
        public let isDraft: Bool
        public let createdAt: Date
        public let updatedAt: Date
        public let mergedAt: Date?
        public let closedAt: Date?
        /// The commit on the main branch that the merge made.
        public let mergeCommit: String?
        public let author: Person
        public let mergedBy: Person?
        public let commits: [Commit]
    }

    /// For example `cgrail/code-grail`.
    public let name: String
    public let mainBranch: String
    /// The newest commits of the main branch.
    public let commits: [Commit]
    /// The pull requests that changed last.
    public let pullRequests: [PullRequest]

    public var id: String { name }
}

/// Reads the repositories for the **Live Map** with the sign-in of the GitHub CLI.
public struct LiveRepositories: Sendable {
    /// The map shows what happened in this time.
    public static let period: TimeInterval = 24 * 3600
    static let limit = 8

    struct Change: Decodable, Equatable {
        let name: String
        let isStarred: Bool
        let changedAt: Date
    }

    let runner: CommandRunner

    public init(runner: CommandRunner) {
        self.runner = runner
    }

    /// The own and the starred repositories that changed in the last day. `nil` when GitHub does not answer.
    public func load(now: Date = .now) async -> [LiveRepository]? {
        guard let changes: [Change] = await read(Self.changesQuery, jq: Self.changesFilter) else { return nil }
        let names = Self.active(changes, now: now)
        // One query for each repository at the same time: one query for all takes too long, and one error would lose all.
        let repositories = await withTaskGroup(of: LiveRepository?.self) { group in
            for name in names { group.addTask { await read(Self.query(for: name, since: now - Self.period), jq: Self.filter) } }
            return await group.reduce(into: [LiveRepository]()) { if let repository = $1 { $0.append(repository) } }
        }
        guard names.isEmpty || !repositories.isEmpty else { return nil }
        return names.compactMap { name in repositories.first { $0.name == name } }
    }

    /// The repositories that changed in the last day: the own ones first, then the starred ones, the newest change first.
    static func active(_ changes: [Change], now: Date) -> [String] {
        let sorted = changes.filter { now.timeIntervalSince($0.changedAt) < period }
            .sorted { ($0.isStarred ? 1 : 0, $1.changedAt) < ($1.isStarred ? 1 : 0, $0.changedAt) }
        // An own repository can have a star too. The names go into the next query.
        return sorted.reduce(into: [String]()) { names, change in
            if !names.contains(change.name), change.name.wholeMatch(of: #/[A-Za-z0-9._-]+/[A-Za-z0-9._-]+/#) != nil { names.append(change.name) }
        }.prefix(limit).map { $0 }
    }

    private func read<Value: Decodable>(_ query: String, jq: String) async -> Value? {
        guard let result = try? await runner.run(GitHubProjects.tool, ["api", "graphql", "-f", "query=" + query, "--jq", jq]),
              result.succeeded else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(Value.self, from: Data(result.output.utf8))
    }

    /// shortcut: the 50 own repositories with the newest pushes and the 100 newest stars. Read more pages if one is missing.
    static let changesQuery = """
        query { viewer { \
        own: repositories(first: 50, ownerAffiliations: OWNER, orderBy: {field: PUSHED_AT, direction: DESC}) { nodes { ...R } } \
        starred: starredRepositories(first: 100, orderBy: {field: STARRED_AT, direction: DESC}) { nodes { ...R } } } } \
        fragment R on Repository { nameWithOwner pushedAt \
        pullRequests(first: 1, orderBy: {field: UPDATED_AT, direction: DESC}) { nodes { updatedAt } } }
        """

    static let changesFilter = """
        def r(s): {name: .nameWithOwner, isStarred: s, changedAt: ([.pushedAt, .pullRequests.nodes[].updatedAt] | map(values) | max)}; \
        .data.viewer | [(.own.nodes[] | r(false)), (.starred.nodes[] | r(true))] | map(select(.changedAt))
        """

    static func query(for name: String, since: Date) -> String {
        let parts = name.split(separator: "/")
        return "query { repository(owner: \"\(parts[0])\", name: \"\(parts[1])\") { ...R } } " + """
            fragment P on Actor { login avatarUrl(size: 64) } \
            fragment C on Commit { oid messageHeadline messageBody committedDate additions deletions changedFilesIfAvailable url \
            author { name user { login avatarUrl(size: 64) } } } \
            fragment R on Repository { nameWithOwner \
            defaultBranchRef { name target { ... on Commit { history(first: 10, since: "\(since.formatted(.iso8601))") { nodes { ...C } } } } } \
            pullRequests(first: 10, orderBy: {field: UPDATED_AT, direction: DESC}) { nodes { \
            number title bodyText url state isDraft createdAt updatedAt mergedAt closedAt mergeCommit { oid } \
            author { ...P } mergedBy { ...P } commits(last: 8) { nodes { commit { ...C } } } } } }
            """
    }

    static let filter = """
        def person: if . then {name: .login, avatar: .avatarUrl} else null end; \
        def text: (. // "")[0:400]; \
        def commit: {oid, title: .messageHeadline, body: (.messageBody | text), date: .committedDate, additions, deletions, \
        files: .changedFilesIfAvailable, url, author: ((.author.user | person) // {name: (.author.name // "Unknown")})}; \
        .data.repository | {name: .nameWithOwner, mainBranch: (.defaultBranchRef.name // "main"), \
        commits: [.defaultBranchRef.target.history.nodes[]? | commit], \
        pullRequests: [.pullRequests.nodes[] | {number, title, body: (.bodyText | text), url, isOpen: (.state == "OPEN"), isDraft, \
        createdAt, updatedAt, mergedAt, closedAt, mergeCommit: .mergeCommit.oid, \
        author: ((.author | person) // {name: "ghost"}), mergedBy: (.mergedBy | person), commits: [.commits.nodes[].commit | commit]}]}
        """
}
