import XCTest
@testable import WorkspaceCore

/// The stop of containers, and the delete of their data.
final class ContainerStopTests: XCTestCase {
    func testStopRemovesTheContainer() async {
        let runner = FakeRunner()
        await ContainerManager(runner: runner).stop(containerName: "ww-x")
        XCTAssertEqual(runner.calls, [["container", "stop", "--signal", "SIGINT", "ww-x"], ["container", "delete", "--force", "ww-x"]])
    }

    func testDeleteDataDeletesOnlyAnExistingVolume() async throws {
        let target = Sample.worktree("a", project: "app")
        let volume = ContainerSpec.dataVolumeName(for: target)
        let list = ["container", "volume", "list", "--format", "json"]

        let empty = FakeRunner()
        empty.on(["container", "volume", "list"], output: "[]")
        try await ContainerManager(runner: empty).deleteData(of: target)
        XCTAssertEqual(empty.calls, [list])

        let runner = FakeRunner()
        runner.on(["container", "volume", "list"], output: #"[{"name":"\#(volume)"}]"#)
        try await ContainerManager(runner: runner).deleteData(of: target)
        XCTAssertEqual(runner.calls, [list, ["container", "volume", "delete", volume]])
    }

    func testDeleteSandboxesDeletesTheVMAndTheContainerOfOnlyTheGivenFolders() async throws {
        let (vm, box, other) = (Sample.worktree("a", project: "app"), Sample.worktree("b", project: "app"), Sample.worktree("c", project: "app"))
        let runner = FakeRunner()
        runner.on(["tart", "list"], output: #"[{"Name":"\#(TartVM.name(for: vm))","Running":false},{"Name":"\#(TartVM.name(for: other))","Running":false}]"#)
        runner.on(["container", "volume", "list"],
                  output: #"[{"name":"\#(ContainerSpec.dataVolumeName(for: box))"},{"name":"\#(ContainerSpec.dataVolumeName(for: other))"}]"#)
        try await ContainerManager(runner: runner).deleteSandboxes(of: [vm, box])
        XCTAssertEqual(runner.calls.filter { $0.contains("delete") }, [
            ["tart", "delete", TartVM.name(for: vm)],
            ["container", "delete", "--force", ContainerSpec.containerName(for: box)],
            ["container", "volume", "delete", ContainerSpec.dataVolumeName(for: box)]
        ])
    }

    func testDeleteSandboxesWithoutTheToolsIsNoError() async throws {
        let runner = FakeRunner()
        runner.on(["tart"], status: 127)
        runner.on(["container"], status: 127)
        try await ContainerManager(runner: runner).deleteSandboxes(of: [Sample.worktree("a", project: "app")])
        XCTAssertFalse(runner.calls.contains { $0.contains("delete") })
    }

    func testStopAllAlsoFindsStoppedContainers() async {
        let runner = FakeRunner()
        await ContainerManager(runner: runner).stopAll()
        XCTAssertEqual(runner.calls.first, ["container", "list", "--all", "--format", "json"])
    }

    func testStopAllStopsEachEditor() async {
        let runner = FakeRunner()
        runner.on(["container", "list"], output: #"[{"id":"ww-a-111111"},{"id":"ww-b-222222"},{"id":"ww-b-222222-data"}]"#)
        await ContainerManager(runner: runner).stopAll()
        let stopped = Set(runner.calls.filter { $0.count > 1 && $0[1] == "stop" }.map { $0.last! })
        XCTAssertEqual(stopped, ["ww-a-111111", "ww-b-222222"])
    }

    func testStopAllRemovesOnlyEditorContainers() async {
        let runner = FakeRunner()
        runner.on(["container", "list"], output: """
        [{"configuration":{"id":"ww-project1-main-abc123","mounts":[{"source":"ww-project1-main-abc123-data"}]}},
         {"configuration":{"id":"postgres"}},
         {"configuration":{"id":"ww-project2-x-def456"}}]
        """)
        await ContainerManager(runner: runner).stopAll()
        let stopped = runner.calls.filter { $0.starts(with: ["container", "delete"]) }.map { $0[3] }
        // The containers stop at the same time, so the order of the calls changes.
        XCTAssertEqual(Set(stopped), ["ww-project1-main-abc123", "ww-project2-x-def456"])
        XCTAssertEqual(stopped.count, 2)
    }

    func testStopAllDoesNothingWhenListFails() async {
        let runner = FakeRunner()
        runner.on(["container", "list"], status: 1)
        await ContainerManager(runner: runner).stopAll()
        XCTAssertEqual(runner.calls.count, 1)
    }
}
