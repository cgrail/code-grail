import XCTest
@testable import WorkspaceCore

final class HomeFeedTests: XCTestCase {
    private let path = "/ws/project1"

    private func git(_ command: [String]) -> [String] {
        ["git"] + HostGit.arguments(in: path, command)
    }

    func testCommitsComeFromTheMainBranch() async {
        let runner = FakeRunner()
        runner.on(git(["symbolic-ref"]), output: "origin/trunk\n")
        _ = await HomeFeed(runner: runner).commits(of: path)
        XCTAssertEqual(runner.calls.last?.suffix(2).last, "origin/trunk")
        XCTAssertTrue(runner.calls.last?.contains("--max-count=3") == true)
    }

    func testBranchesSkipOriginHeadAndTheMainBranch() async {
        let s = GitHistory.separator
        let runner = FakeRunner()
        runner.on(git(["symbolic-ref"]), output: "origin/main\n")
        runner.on(git(["for-each-ref"]), output: [
            "origin\(s)1700000300", "origin/main\(s)1700000200", "origin/feature1\(s)1700000100",
        ].joined(separator: "\n") + "\n")
        let branches = await HomeFeed(runner: runner).branches(of: path)
        XCTAssertEqual(branches, [RecentChange(projectPath: path, title: "feature1",
                                               date: Date(timeIntervalSince1970: 1_700_000_100), kind: .branch)])
    }

    func testPullRequestsComeFromTheGitHubRepositoryOfOrigin() async {
        let runner = FakeRunner()
        runner.on(git(["config"]), output: "git@github.com:me/project1.git\n")
        runner.on(["gh"], output: #"[{"number":12,"title":"Add login","createdAt":"2026-12-18T10:00:00Z","url":"https://github.com/me/project1/pull/12","headRefName":"login","author":{"login":"ann"}}]"#)
        let pullRequests = await HomeFeed(runner: runner).pullRequests(of: path)
        XCTAssertEqual(pullRequests.map(\.title), ["Add login"])
        XCTAssertEqual(pullRequests.first?.kind, .pullRequest(number: 12, url: URL(string: "https://github.com/me/project1/pull/12")!))
        XCTAssertEqual(runner.calls.last, ["gh", "pr", "list", "--repo", "me/project1", "--limit", "5",
                                           "--json", "number,title,createdAt,url,headRefName,author"])
    }

    func testPullRequestsWithAWorktreeAreLeftOut() {
        func pullRequest(_ number: Int, branch: String) -> PullRequest {
            PullRequest(number: number, title: "t", createdAt: .now, url: URL(string: "https://github.com")!,
                        headRefName: branch, author: .init(login: "ann"))
        }
        let pullRequests = [pullRequest(1, branch: "a"), pullRequest(2, branch: "b"), pullRequest(3, branch: "c")]

        let open = HomeFeed.notCheckedOut(pullRequests, branches: ["main", "pr-1", nil, "c"])

        XCTAssertEqual(open.map(\.number), [2])
    }

    func testGitHubRepositoryFromHTTPSAndSSHOnly() {
        XCTAssertEqual(HomeFeed.gitHubRepository(remoteURL: "https://github.com/me/project1.git\n"), "me/project1")
        XCTAssertEqual(HomeFeed.gitHubRepository(remoteURL: "https://github.com/me/project1"), "me/project1")
        XCTAssertEqual(HomeFeed.gitHubRepository(remoteURL: "git@github.com:me/project1.git"), "me/project1")
        XCTAssertNil(HomeFeed.gitHubRepository(remoteURL: "https://gitlab.com/me/project1.git"))
    }

    func testNewestSortsAllProjectsByDate() {
        let old = RecentChange(projectPath: "/a", title: "old", date: Date(timeIntervalSince1970: 1), kind: .branch)
        let new = RecentChange(projectPath: "/b", title: "new", date: Date(timeIntervalSince1970: 2), kind: .branch)
        XCTAssertEqual(HomeFeed.newest([old, new], limit: 1), [new])
    }

    func testAgeIsJustNowForTheLastMinute() {
        let now = Date()
        XCTAssertEqual(Age.text(of: now.addingTimeInterval(-30), now: now), "just now")
        XCTAssertNotEqual(Age.text(of: now.addingTimeInterval(-7200), now: now), "just now")
    }
}
