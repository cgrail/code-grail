import XCTest
@testable import WorkspaceCore

final class WorkingChangesTests: XCTestCase {
    private func git(_ command: String...) -> [String] {
        ["git"] + HostGit.arguments(in: "/ws/p", command)
    }

    func testListsChangedAndNewFiles() async throws {
        let runner = FakeRunner()
        runner.on(git("diff"), output: ["M", "a.swift", ""].joined(separator: "\0"))
        runner.on(git("ls-files"), output: ["new.txt", "dir/b c.md", ""].joined(separator: "\0"))

        let files = try await WorkingChanges(runner: runner).files(in: "/ws/p")

        XCTAssertEqual(files, [
            ChangedFile(status: "M", path: "a.swift", oldPath: nil),
            ChangedFile(status: "?", path: "new.txt", oldPath: nil),
            ChangedFile(status: "?", path: "dir/b c.md", oldPath: nil),
        ])
        XCTAssertTrue(runner.calls[0].contains("--no-ext-diff"))
        XCTAssertEqual(runner.calls[1].suffix(3), ["--others", "--exclude-standard", "-z"])
    }

    func testDiffOfANewFileComparesWithNothing() async throws {
        let runner = FakeRunner()
        runner.on(git("diff"), status: 1, output: "@@ -0,0 +1 @@\n+hello\n")

        let lines = try await WorkingChanges(runner: runner).diff(of: ChangedFile(status: "?", path: "new.txt", oldPath: nil), in: "/ws/p")

        XCTAssertEqual(lines.last, DiffLine(kind: .added, text: "hello", oldNumber: nil, newNumber: 1))
        XCTAssertEqual(runner.calls[0].suffix(3), ["--", "/dev/null", "new.txt"])
        XCTAssertTrue(runner.calls[0].contains("--no-index"))
    }

    func testDiffOfANewFileFailsOnAnError() async {
        let runner = FakeRunner()
        runner.on(git("diff"), status: 2, errorOutput: "fatal")

        do {
            _ = try await WorkingChanges(runner: runner).diff(of: ChangedFile(status: "?", path: "x", oldPath: nil), in: "/ws/p")
            XCTFail("expected an error")
        } catch {}
    }

    func testDiffOfAChangedFileComparesWithTheLastCommit() async throws {
        let runner = FakeRunner()
        _ = try await WorkingChanges(runner: runner).diff(of: ChangedFile(status: "R", path: "new.md", oldPath: "old.md"), in: "/ws/p")
        XCTAssertEqual(Array(runner.calls[0].prefix(9)), git("diff", "HEAD"))
        XCTAssertEqual(runner.calls[0].suffix(3), ["--", "old.md", "new.md"])
    }

    func testCommitStagesAllAndUsesTheIdentity() async throws {
        let runner = FakeRunner()

        try await WorkingChanges(runner: runner).commit(message: "Fix the bug",
            identity: GitIdentity(name: "Ann Lee", email: "ann@example.com"), in: "/ws/p")

        XCTAssertEqual(runner.calls, [
            git("add", "--all"),
            git("-c", "user.name=Ann Lee", "-c", "user.email=ann@example.com", "commit", "--quiet", "--message", "Fix the bug"),
        ])
    }

    func testSuggestsAMessageWithClaudeWithoutTools() async throws {
        let runner = FakeRunner()
        runner.on(git("diff"), output: "+print(1)\n")
        runner.on(git("ls-files"), output: "new.txt\0")
        runner.on(["sh"], output: "\nAdd a greeting\n")

        let message = try await WorkingChanges(runner: runner).suggestMessage(in: "/ws/p")

        XCTAssertEqual(message, "Add a greeting")
        let claude = try XCTUnwrap(runner.calls.last)
        XCTAssertTrue(claude[2].contains(#"--tools "" --strict-mcp-config"#))
        XCTAssertTrue(claude.last!.contains("New files:\nnew.txt"))
        XCTAssertTrue(claude.last!.hasSuffix("Diff:\n+print(1)\n"))
    }

    func testPromptStaysShort() {
        let prompt = WorkingChanges.prompt(diff: String(repeating: "x", count: 100_000), newFiles: [])
        XCTAssertEqual(prompt.count, WorkingChanges.promptLimit)
    }
}
