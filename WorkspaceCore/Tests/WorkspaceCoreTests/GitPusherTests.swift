import XCTest
@testable import WorkspaceCore

final class GitPusherTests: XCTestCase {
    private let target = Sample.worktree("project1-feature", project: "project1", branch: "feature/login")
    private var git: [String] { ["git", "-C", target.path] }

    func testBranchWithUpstreamPushesToIt() async throws {
        let runner = FakeRunner()
        runner.on(git + ["rev-parse"], output: "origin/feature/login\n")
        runner.on(git + ["push"], errorOutput: "To github.com:me/project1.git\n   1a2b..3c4d  feature/login -> feature/login\n")

        let report = try await GitPusher(runner: runner).push(target)

        XCTAssertEqual(runner.calls.last, git + ["push"])
        XCTAssertEqual(report, "To github.com:me/project1.git\n   1a2b..3c4d  feature/login -> feature/login")
    }

    func testBranchWithoutUpstreamGoesToOrigin() async throws {
        let runner = FakeRunner()
        runner.on(git + ["rev-parse"], status: 128, errorOutput: "fatal: no upstream configured")
        runner.on(git + ["remote"], output: "backup\norigin\n")

        try await GitPusher(runner: runner).push(target)

        XCTAssertEqual(runner.calls.last, git + ["push", "--set-upstream", "origin", "feature/login"])
    }

    func testWithoutOriginTheFirstRemoteGetsTheBranch() async throws {
        let runner = FakeRunner()
        runner.on(git + ["rev-parse"], status: 128)
        runner.on(git + ["remote"], output: "backup\nmirror\n")

        try await GitPusher(runner: runner).push(target)

        XCTAssertEqual(runner.calls.last, git + ["push", "--set-upstream", "backup", "feature/login"])
    }

    func testProjectWithoutRemoteFails() async {
        let runner = FakeRunner()
        runner.on(git + ["rev-parse"], status: 128)
        runner.on(git + ["remote"], output: "")

        await assertThrows(PushError.noRemote) { try await GitPusher(runner: runner).push(self.target) }
        XCTAssertFalse(runner.calls.contains { $0.contains("push") })
    }

    func testDetachedHeadFailsWithoutGit() async {
        let runner = FakeRunner()
        let detached = EditorTarget(path: "/ws/worktrees/x", name: "x", branch: nil, kind: .worktree, projectPath: "/ws/p")

        await assertThrows(PushError.detachedHead) { try await GitPusher(runner: runner).push(detached) }
        XCTAssertTrue(runner.calls.isEmpty)
    }

    func testRejectedPushReportsTheGitError() async {
        let runner = FakeRunner()
        runner.on(git + ["push"], status: 1, errorOutput: "! [rejected] feature/login -> feature/login (fetch first)")

        do {
            try await GitPusher(runner: runner).push(target)
            XCTFail("The push must fail")
        } catch {
            XCTAssertTrue(error.localizedDescription.contains("[rejected]"))
        }
    }

    func testErrorTextsTellWhatToDo() {
        XCTAssertEqual(PushError.detachedHead.localizedDescription,
                       "The folder has no branch. Check out a branch, then push again.")
        XCTAssertEqual(PushError.noRemote.localizedDescription,
                       "The project has no remote. Add a remote, then push again.")
    }

    private func assertThrows(_ expected: PushError, _ body: () async throws -> Void,
                              file: StaticString = #filePath, line: UInt = #line) async {
        do {
            try await body()
            XCTFail("Expected \(expected)", file: file, line: line)
        } catch {
            XCTAssertEqual(error as? PushError, expected, file: file, line: line)
        }
    }
}
