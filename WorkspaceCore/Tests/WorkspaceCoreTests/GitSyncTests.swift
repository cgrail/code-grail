import XCTest
@testable import WorkspaceCore

final class GitSyncTests: XCTestCase {
    private let target = Sample.worktree("project1-main", project: "project1")

    func testLabelShowsBehindThenAhead() {
        XCTAssertEqual(BranchSync(ahead: 1, behind: 3).label, "↓3 ↑1")
        XCTAssertEqual(BranchSync(ahead: 0, behind: 2).label, "↓2")
        XCTAssertEqual(BranchSync(ahead: 0, behind: 0).label, "")
    }

    func testFetchesAllRemotesWithTheGitHubSignIn() async throws {
        let runner = FakeRunner()
        try await GitSync(runner: runner).fetch(projectPath: target.projectPath)
        XCTAssertEqual(runner.calls, [["git"] + HostGit.arguments(in: target.projectPath, [
            "-c", "credential.helper=", "-c", "credential.helper=!gh auth git-credential",
            "fetch", "--all", "--prune", "--quiet"])])
    }

    func testStatusReadsAheadAndBehind() async {
        let runner = FakeRunner()
        runner.on(["git", "-C", target.path], output: "2\t5\n")
        let sync = await GitSync(runner: runner).status(of: target)
        XCTAssertEqual(sync, BranchSync(ahead: 2, behind: 5))
    }

    func testStatusIsNilWithoutUpstream() async {
        let runner = FakeRunner()
        runner.on(["git", "-C", target.path], status: 128, errorOutput: "fatal: no upstream configured")
        let sync = await GitSync(runner: runner).status(of: target)
        XCTAssertNil(sync)
    }

    func testUpdateOnlyFastForwards() async throws {
        let runner = FakeRunner()
        try await GitSync(runner: runner).update(target)
        XCTAssertEqual(runner.calls, [["git"] + HostGit.arguments(in: target.path, ["merge", "--ff-only", "@{upstream}"])])
    }

    func testUpdateThrowsWhenGitRefuses() async {
        let runner = FakeRunner()
        runner.on(["git", "-C", target.path], status: 128, errorOutput: "fatal: Not possible to fast-forward")
        do {
            try await GitSync(runner: runner).update(target)
            XCTFail("expected an error")
        } catch {
            XCTAssertTrue(error.localizedDescription.contains("Not possible to fast-forward"))
        }
    }
}
