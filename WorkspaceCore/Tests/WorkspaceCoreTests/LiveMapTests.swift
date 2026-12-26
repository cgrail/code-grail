import XCTest
@testable import WorkspaceCore

final class LiveMapTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let ann = LiveRepository.Person(name: "ann", avatar: nil), bob = LiveRepository.Person(name: "bob", avatar: nil)

    private func ago(_ hours: Double) -> Date { now - hours * 3600 }

    private func commit(_ oid: String, _ hours: Double) -> LiveRepository.Commit {
        .init(oid: oid, title: "Commit " + oid, body: "Why", date: ago(hours), additions: 4, deletions: 2, files: 1,
              url: URL(string: "https://github.com/a/b/commit/" + oid)!, author: ann)
    }

    private func pullRequest(_ number: Int, created: Double, updated: Double, merged: Double? = nil, closed: Double? = nil,
                             commits: [LiveRepository.Commit] = []) -> LiveRepository.PullRequest {
        .init(number: number, title: "PR \(number)", body: "", url: URL(string: "https://github.com/a/b/pull/\(number)")!,
              isOpen: merged == nil && closed == nil, isDraft: false, createdAt: ago(created), updatedAt: ago(updated),
              mergedAt: merged.map(ago), closedAt: (merged ?? closed).map(ago), mergeCommit: merged == nil ? nil : "merge\(number)",
              author: ann, mergedBy: merged == nil ? nil : bob, commits: commits)
    }

    private func map(_ pullRequests: [LiveRepository.PullRequest], commits: [LiveRepository.Commit] = [], limit: Int = 12) -> LiveMap? {
        LiveMap(LiveRepository(name: "a/b", mainBranch: "main", commits: commits, pullRequests: pullRequests), now: now, limit: limit)
    }

    func testNothingInTheLastDayGivesNoMap() {
        XCTAssertNil(map([pullRequest(1, created: 90, updated: 30, commits: [commit("a", 40)])], commits: [commit("m", 25)]))
    }

    func testAnOpenPullRequestGoesFromItsStartToItsRowAtTheTop() throws {
        let map = try XCTUnwrap(map([pullRequest(1, created: 3, updated: 1, commits: [commit("a", 2)])], commits: [commit("m", 1)]))
        XCTAssertEqual(map.rows.map(\.event), [.open, .pushed, .pushed, .started])
        XCTAssertEqual(map.rows.map(\.lane), [1, 0, 1, 1])
        XCTAssertEqual(map.rows.map { $0.strands[0].above }, [.none, .dashed, .dashed, .solid])
        XCTAssertEqual(map.rows.map { $0.strands[0].below }, [.dashed, .dashed, .solid, .none])
        XCTAssertEqual(map.rows.map { $0.strands[0].joinsMain }, [true, false, false, true])
        XCTAssertEqual(map.openCount, 1)
        XCTAssertEqual(map.laneCount, 2)
        XCTAssertEqual(map.rows.map(\.title), ["PR 1", "Commit m", "Commit a", "PR 1"])
        XCTAssertEqual(map.rows[1].details, "Why")
        XCTAssertEqual(map.rows[2].url?.lastPathComponent, "a")
    }

    func testAMergeEndsTheLaneAndItsCommitShowsOnce() throws {
        let merged = pullRequest(1, created: 40, updated: 2, merged: 2, commits: [commit("a", 5)])
        let map = try XCTUnwrap(map([merged], commits: [commit("merge1", 2), commit("a", 5), commit("m", 6)]))
        XCTAssertEqual(map.rows.map(\.event), [.merged, .pushed, .pushed])
        XCTAssertEqual(map.people, [bob, ann])
        // It started before the last day, so its line comes from below.
        XCTAssertEqual(map.rows.map { $0.strands[0].below }, [.solid, .solid, .solid])
        XCTAssertEqual(map.rows.map { $0.strands[0].joinsMain }, [true, false, false])
    }

    func testLanesThatDoNotOverlapShareAPlace() throws {
        let map = try XCTUnwrap(map([pullRequest(1, created: 3, updated: 1, closed: 1), pullRequest(2, created: 9, updated: 5, merged: 5),
                                     pullRequest(3, created: 10, updated: 2, merged: 2)]))
        XCTAssertEqual(map.rows.map(\.event), [.closed, .merged, .started, .merged, .started, .started])
        XCTAssertEqual(map.rows.map(\.lane), [1, 2, 1, 1, 1, 2])
        XCTAssertFalse(map.rows[0].strands[0].joinsMain, "a closed pull request does not reach the main branch")
        XCTAssertEqual(map.laneCount, 3)
    }

    func testACommentShowsAnOpenPullRequestWithoutALine() throws {
        let map = try XCTUnwrap(map([pullRequest(1, created: 90, updated: 1)], commits: [commit("m", 2)]))
        XCTAssertEqual(map.rows.map(\.event), [.open, .pushed])
        XCTAssertEqual(map.rows.map(\.strands.count), [1, 0])
        XCTAssertEqual(map.rows[0].strands[0].below, .none)
        XCTAssertEqual(self.map([], commits: (1...20).map { commit("\($0)", Double($0)) }, limit: 5)?.rows.count, 5)
    }

    func testPutsTheOwnRepositoriesFirst() {
        let change = { LiveRepositories.Change(name: $0, isStarred: $1, changedAt: self.ago($2)) }
        XCTAssertEqual(LiveRepositories.active([change("x/star", true, 1), change("me/old", false, 30), change("me/a", false, 5),
                                                change("me/b", false, 2), change("me/a", true, 5), change("x/\") {", true, 1)], now: now),
                       ["me/b", "me/a", "x/star"])
    }

    func testReadsTheActiveRepositories() async throws {
        let runner = FakeRunner()
        let date = ago(1).formatted(.iso8601)
        runner.on(["gh", "api", "graphql", "-f", "query=" + LiveRepositories.changesQuery],
                  output: #"[{"name":"me/a","isStarred":false,"changedAt":"\#(date)"}]"#)
        runner.on(["gh"], output: #"{"name":"me/a","mainBranch":"main","commits":[],"pullRequests":[]}"#)
        let repositories = await LiveRepositories(runner: runner).load(now: now)
        XCTAssertEqual(repositories, [LiveRepository(name: "me/a", mainBranch: "main", commits: [], pullRequests: [])])
        XCTAssertEqual(repositories?.first?.id, "me/a")
        XCTAssertTrue(runner.calls[1][4].contains(#"repository(owner: "me", name: "a")"#))

        let failing = FakeRunner()
        failing.on(["gh", "api", "graphql", "-f", "query=" + LiveRepositories.changesQuery],
                   output: #"[{"name":"me/a","isStarred":false,"changedAt":"\#(date)"}]"#)
        failing.on(["gh"], status: 1)
        let lost = await LiveRepositories(runner: failing).load(now: now)
        XCTAssertNil(lost, "the last map stays")

        let offline = FakeRunner()
        offline.on(["gh"], status: 1)
        let none = await LiveRepositories(runner: offline).load(now: now)
        XCTAssertNil(none)
        let quiet = FakeRunner()
        quiet.on(["gh"], output: "[]")
        let empty = await LiveRepositories(runner: quiet).load(now: now)
        XCTAssertEqual(empty, [])
        XCTAssertEqual(quiet.calls.count, 1)
    }
}
