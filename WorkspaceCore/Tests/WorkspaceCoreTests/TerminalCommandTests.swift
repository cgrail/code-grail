import XCTest
@testable import WorkspaceCore

final class TerminalCommandTests: XCTestCase {
    func testContainerShellStartsFishAsDevInTheTargetFolder() throws {
        let target = Sample.worktree("project1-main", project: "project1")

        let line = TerminalCommand.containerShell(for: target)

        let words = try shellWords(line)
        XCTAssertEqual(Array(words.prefix(4)), ["/usr/bin/env", "PATH=\(HostSearchPath.value)", "container", "exec"])
        XCTAssertTrue(line.contains("--user dev --workdir \(target.path)"))
        XCTAssertTrue(words.contains("CLAUDE_CONFIG_DIR=/data/claude"))
        XCTAssertEqual(Array(words.suffix(6)),
                       [ContainerSpec.containerName(for: target), "env", "-u", "WW_TOKEN", "fish", "--login"])
    }

    func testQuotesSpacesAndQuotesForTheShell() throws {
        let words = ["/Users/me/My Projects/it's", "plain-word", "", "$HOME;rm"]

        XCTAssertEqual(try shellWords(TerminalCommand.line(words)), words)
        XCTAssertEqual(TerminalCommand.quoted("plain-word"), "plain-word")
    }

    func testFollowLogShowsTheWholeFileAndNewLines() throws {
        XCTAssertEqual(try shellWords(TerminalCommand.followLog(path: "/tmp/my log.txt")),
                       ["/usr/bin/tail", "-n", "+1", "-F", "/tmp/my log.txt"])
    }

    func testInstallGitLFSThenChecksOutTheClone() throws {
        let words = try shellWords(TerminalCommand.installGitLFS(checkingOut: "/ws/my repo"))

        XCTAssertEqual(Array(words.prefix(2)), ["/bin/sh", "-c"])
        XCTAssertEqual(words.count, 3)
        XCTAssertEqual(words[2], "PATH=\(HostSearchPath.value); export PATH; brew install git-lfs && cd '/ws/my repo'"
                       + " && git restore --source=HEAD :/")
    }

    /// The words that `/bin/sh` makes of `line`.
    private func shellWords(_ line: String) throws -> [String] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        let script = #"eval "set -- $1"; for word in "$@"; do printf '%s\0' "$word"; done"#
        process.arguments = ["-c", script, "sh", line]
        let output = Pipe()
        process.standardOutput = output
        try process.run()
        process.waitUntilExit()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        return String(decoding: data, as: UTF8.self).split(separator: "\0", omittingEmptySubsequences: false)
            .dropLast().map(String.init)
    }
}
