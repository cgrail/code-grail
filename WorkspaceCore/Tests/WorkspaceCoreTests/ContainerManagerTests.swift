import XCTest
@testable import WorkspaceCore

final class ContainerManagerTests: XCTestCase {
    private var buildFolder: URL!

    override func setUp() {
        buildFolder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: buildFolder)
    }

    private func manager(_ runner: FakeRunner) -> ContainerManager {
        ContainerManager(runner: runner, buildFolder: buildFolder)
    }

    func testPrepareBuildsMissingImageAndCreatesVolumes() async throws {
        let runner = FakeRunner()
        runner.on(["container", "image", "list"], output: "[]")
        runner.on(["container", "volume", "list"], output: #"[{"name":"ww-claude"}]"#)
        try await manager(runner).prepare(userID: 501)

        let calls = runner.calls
        XCTAssertEqual(calls.first, ["container", "system", "start", "--enable-kernel-install"])
        let build = try XCTUnwrap(calls.first { $0.count > 1 && $0[1] == "build" })
        XCTAssertTrue(build.contains("USER_UID=501"))
        XCTAssertTrue(build.contains(ImageFiles.imageTag))
        let created = calls.filter { $0.count > 2 && $0[1] == "volume" && $0[2] == "create" }.map { $0[3] }
        XCTAssertEqual(created, ["ww-vscode-cli", "ww-vscode-extensions"])

        let files = try FileManager.default.contentsOfDirectory(atPath: buildFolder.path)
        XCTAssertEqual(Set(files), Set(ImageFiles.all.keys))
    }

    func testPrepareSkipsBuildWhenImageExistsAndRunsOnce() async throws {
        let runner = FakeRunner()
        runner.on(["container", "image", "list"], output: #"[{"reference":"\#(ImageFiles.imageTag)"}]"#)
        let subject = manager(runner)
        try await subject.prepare(userID: 501)
        try await subject.prepare(userID: 501)

        XCTAssertFalse(runner.calls.contains { $0.count > 1 && $0[1] == "build" })
        XCTAssertEqual(runner.calls.filter { $0.starts(with: ["container", "system", "start"]) }.count, 1)
    }

    func testPrepareFailsWhenSystemDoesNotStart() async {
        let runner = FakeRunner()
        runner.on(["container", "system"], status: 1, errorOutput: "not installed")
        do {
            try await manager(runner).prepare(userID: 501)
            XCTFail("Expected an error")
        } catch {
            XCTAssertTrue(error.localizedDescription.contains("not installed"))
        }
    }

    func testRebuildImageAlwaysBuilds() async throws {
        let runner = FakeRunner()
        try await manager(runner).rebuildImage(userID: 502)
        XCTAssertTrue(runner.calls.contains { $0.contains("USER_UID=502") })
    }

    func testStartRemovesOldContainerThenRuns() async throws {
        let runner = FakeRunner()
        let spec = ContainerSpec(target: Sample.worktree("project1-main", project: "project1"),
                                 settings: .defaults, hostPort: 1, token: "t", gitIdentity: nil)
        try await manager(runner).start(spec)

        let calls = runner.calls
        XCTAssertEqual(calls.first, ["container", "delete", "--force", spec.containerName])
        XCTAssertTrue(calls.contains(["container", "volume", "create", ContainerSpec.dataVolumeName(for: spec.target)]))
        XCTAssertEqual(calls.last, ["container"] + spec.runArguments)
    }

    func testStopAllStopsOnlyEditorContainers() async {
        let runner = FakeRunner()
        runner.on(["container", "list"], output: """
        [{"configuration":{"id":"ww-project1-main-abc123","mounts":[{"source":"ww-project1-main-abc123-data"}]}},
         {"configuration":{"id":"postgres"}},
         {"configuration":{"id":"ww-project2-x-def456"}}]
        """)
        await manager(runner).stopAll()
        let stopped = runner.calls.filter { $0.count > 2 && $0[1] == "stop" }.map { $0[2] }
        XCTAssertEqual(stopped, ["ww-project1-main-abc123", "ww-project2-x-def456"])
    }

    func testStopAllDoesNothingWhenListFails() async {
        let runner = FakeRunner()
        runner.on(["container", "list"], status: 1)
        await manager(runner).stopAll()
        XCTAssertEqual(runner.calls.count, 1)
    }

    func testLogsReturnsLastLines() async {
        let runner = FakeRunner()
        let lines = (1...40).map { "line \($0)" }.joined(separator: "\n")
        runner.on(["container", "logs"], output: lines)
        let logs = await manager(runner).logs(containerName: "ww-x")
        XCTAssertTrue(logs.hasPrefix("line 11"))
        XCTAssertTrue(logs.hasSuffix("line 40"))
    }

    func testGitIdentity() async {
        let runner = FakeRunner()
        runner.on(["git", "config", "--global", "user.name"], output: "Christian\n")
        runner.on(["git", "config", "--global", "user.email"], output: "c@example.com\n")
        let identity = await manager(runner).gitIdentity()
        XCTAssertEqual(identity, GitIdentity(name: "Christian", email: "c@example.com"))
    }

    func testGitIdentityMissing() async {
        let runner = FakeRunner()
        runner.on(["git", "config", "--global", "user.email"], status: 1)
        let identity = await manager(runner).gitIdentity()
        XCTAssertNil(identity)
    }

    func testMissingToolGivesInstallHelp() async {
        let runner = FakeRunner()
        runner.on(["container"], status: 127, errorOutput: "env: container: No such file or directory")

        do {
            try await manager(runner).prepare(userID: 501)
            XCTFail("Expected an error")
        } catch {
            XCTAssertEqual(error as? ContainerManagerError, .notInstalled)
            XCTAssertTrue(error.localizedDescription.contains("https://github.com/apple/container/releases"))
        }
    }

    func testFailedSystemStartKeepsTheErrorText() async {
        let runner = FakeRunner()
        runner.on(["container", "system", "start"], status: 1, errorOutput: "apiserver did not start")

        do {
            try await manager(runner).rebuildImage(userID: 501)
            XCTFail("Expected an error")
        } catch {
            XCTAssertEqual(error.localizedDescription, "container system start failed with status 1: apiserver did not start")
        }
    }
}
