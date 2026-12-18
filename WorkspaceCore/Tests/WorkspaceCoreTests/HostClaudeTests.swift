import XCTest
@testable import WorkspaceCore

final class HostClaudeTests: XCTestCase {
    private var claudeDir: URL!
    private var stagingDir: URL!

    override func setUpWithError() throws {
        let base = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        claudeDir = base.appendingPathComponent(".claude")
        stagingDir = base.appendingPathComponent("staging")
        try FileManager.default.createDirectory(at: claudeDir, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: base) }
    }

    func testCopiesSettingsAndListsOnlyFoldersThatExist() throws {
        try Data("{\"model\":\"opus\"}".utf8).write(to: claudeDir.appendingPathComponent("settings.json"))
        let skills = claudeDir.appendingPathComponent("skills")
        try FileManager.default.createDirectory(at: skills, withIntermediateDirectories: true)

        let host = try HostClaude.prepare(claudeDir: claudeDir, stagingDir: stagingDir)

        XCTAssertEqual(host.folders, [skills.path])
        XCTAssertEqual(try String(contentsOf: stagingDir.appendingPathComponent("settings.json"), encoding: .utf8),
                       "{\"model\":\"opus\"}")
    }

    func testRemovesTheOldCopyWhenTheMacHasNoSettings() throws {
        try FileManager.default.createDirectory(at: stagingDir, withIntermediateDirectories: true)
        try Data("{}".utf8).write(to: stagingDir.appendingPathComponent("settings.json"))

        _ = try HostClaude.prepare(claudeDir: claudeDir, stagingDir: stagingDir)

        XCTAssertFalse(FileManager.default.fileExists(atPath: stagingDir.appendingPathComponent("settings.json").path))
    }

    func testContainerMountsEverythingReadOnly() {
        let host = HostClaude(claudeDir: "/Users/me/.claude", folders: ["/Users/me/.claude/plugins"],
                              settingsFolder: "/tmp/staging")
        let spec = ContainerSpec(target: Sample.worktree("p-main", project: "p"), settings: .defaults,
                                 hostPort: 1, token: "t", gitIdentity: nil, hostClaude: host)
        let args = spec.runArguments
        let mounts = args.indices.filter { args[$0] == "--mount" }.map { args[$0 + 1] }

        XCTAssertEqual(mounts, ["type=bind,source=/Users/me/.claude/plugins,target=/Users/me/.claude/plugins,readonly",
                                "type=bind,source=/tmp/staging,target=/data/host-claude,readonly"])
        XCTAssertTrue(args.contains("WW_HOST_CLAUDE=/Users/me/.claude"))
    }
}
