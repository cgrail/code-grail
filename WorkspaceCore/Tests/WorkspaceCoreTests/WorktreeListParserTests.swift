import XCTest
@testable import WorkspaceCore

final class WorktreeListParserTests: XCTestCase {
    func testParsesMainCheckoutAndWorktrees() {
        let output = """
        worktree /ws/project1
        HEAD 1111111111111111111111111111111111111111
        branch refs/heads/main

        worktree /ws/worktrees/project1-feature1
        HEAD 2222222222222222222222222222222222222222
        branch refs/heads/feature/one

        """
        XCTAssertEqual(WorktreeListParser.parse(output), [
            WorktreeEntry(path: "/ws/project1", branch: "main"),
            WorktreeEntry(path: "/ws/worktrees/project1-feature1", branch: "feature/one")
        ])
    }

    func testDetachedHeadHasNoBranch() {
        let output = "worktree /ws/a\nHEAD 3333\ndetached\n"
        XCTAssertEqual(WorktreeListParser.parse(output), [WorktreeEntry(path: "/ws/a", branch: nil)])
    }

    func testBareEntryIsMarked() {
        let output = "worktree /ws/bare.git\nbare\n\nworktree /ws/b\nHEAD 4\nbranch refs/heads/x"
        XCTAssertEqual(WorktreeListParser.parse(output), [
            WorktreeEntry(path: "/ws/bare.git", branch: nil, isBare: true),
            WorktreeEntry(path: "/ws/b", branch: "x")
        ])
    }

    func testEmptyOutputGivesNoEntries() {
        XCTAssertEqual(WorktreeListParser.parse(""), [])
    }
}
