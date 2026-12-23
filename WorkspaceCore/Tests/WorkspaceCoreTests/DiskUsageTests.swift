import XCTest
@testable import WorkspaceCore

final class DiskUsageTests: XCTestCase {
    private let worktree = Sample.worktree("project1-login", project: "project1")
    private var project: Project { Sample.project("project1", worktrees: [worktree]) }

    func testAddsTheFoldersAndFindsTheVolumesOfGoneFolders() async {
        let runner = FakeRunner()
        let volume = ContainerSpec.dataVolumeName(for: worktree)
        runner.on(["container", "volume", "list"], output: """
            [{"configuration":{"name":"\(volume)","source":"/v/a.img","sizeInBytes":1}},
             {"configuration":{"name":"ww-gone-123-data","source":"/v/gone.img","sizeInBytes":1}},
             {"configuration":{"name":"ww-vscode-extensions","source":"/v/ext.img","sizeInBytes":1}}]
            """)
        runner.on(["du"], status: 1, output: "10\t\(Sample.root)/project1\n5\t\(worktree.path)\n3\t/v/a.img\n2\t/v/gone.img\n")

        let usage = await DiskUsage(runner: runner).usage(of: [project], groups: [])

        XCTAssertEqual(usage, WorkspaceDiskUsage(
            projects: [project.path: ProjectDiskUsage(folders: 15 * 1024, volumes: [worktree.path: 3 * 1024])],
            groups: [:],
            unusedVolumes: ["ww-gone-123-data": 2 * 1024]))
        XCTAssertEqual(usage.projects[project.path]?.volumesTotal, 3 * 1024)
        XCTAssertEqual(runner.calls.last, ["du", "-sk", Sample.root + "/project1", worktree.path, "/v/a.img", "/v/gone.img"])
    }

    func testTheSizeOfAContainerIsItsSystemAndItsData() async {
        let runner = FakeRunner()
        let volume = "/App Support/volumes/x-data/volume.img"
        let system = "/App Support/containers/\(ContainerSpec.containerName(for: worktree))/rootfs.ext4"
        runner.on(["container", "volume", "list"], output: """
            [{"configuration":{"name":"\(ContainerSpec.dataVolumeName(for: worktree))","source":"\(volume)"}}]
            """)
        runner.on(["du", "-sk", system, volume], output: "10\t\(system)\n3\t\(volume)\n")

        let size = await DiskUsage(runner: runner).containerBytes(of: worktree)
        XCTAssertEqual(size, 13 * 1024)

        // No container: only the data volume is there, or nothing.
        let stopped = FakeRunner()
        stopped.on(["container", "volume", "list"], output: """
            [{"configuration":{"name":"\(ContainerSpec.dataVolumeName(for: worktree))","source":"\(volume)"}}]
            """)
        stopped.on(["du"], status: 1, output: "3\t\(volume)\n")
        let stoppedSize = await DiskUsage(runner: stopped).containerBytes(of: worktree)
        XCTAssertNil(stoppedSize)
        let missingSize = await DiskUsage(runner: FakeRunner()).containerBytes(of: worktree)
        XCTAssertNil(missingSize)
    }

    func testWithoutTheContainerToolCountsOnlyTheFolders() async {
        let runner = FakeRunner()
        runner.on(["container"], status: 1)
        runner.on(["du"], output: "bad line\n7\t\(Sample.root)/project1\n")

        let usage = await DiskUsage(runner: runner).usage(of: [project], groups: [])

        XCTAssertEqual(usage.projects[project.path], ProjectDiskUsage(folders: 7 * 1024, volumes: [:]))
        XCTAssertEqual(usage.unusedVolumes, [:])
    }

    func testOnlyTheVolumesOfStoppedContainersCanGo() {
        let usage = ProjectDiskUsage(folders: 0, volumes: [project.path: 1, worktree.path: 1])

        XCTAssertEqual(usage.deletableVolumes(of: project, running: [project.path]), [ContainerSpec.dataVolumeName(for: worktree)])
        XCTAssertEqual(ProjectDiskUsage(folders: 0, volumes: [:]).deletableVolumes(of: project, running: []), [])
    }

    func testCollectsTheGarbageOfTheProjectWithoutItsHooks() async throws {
        let runner = FakeRunner()

        try await DiskUsage(runner: runner).collectGarbage(in: project)

        XCTAssertEqual(runner.calls, [["git"] + HostGit.arguments(in: project.path, ["gc", "--quiet"])])
    }

    func testMeasuresAndDeletesTheBuildCache() async throws {
        let runner = FakeRunner()
        let builder = "/App Support/containers/buildkit"
        runner.on(["container", "system", "status"], output: #"{"paths":{"appRoot":"/App Support/"},"status":"running"}"#)
        runner.on(["du", "-sk", builder], output: "9\t\(builder)\n")

        let size = await DiskUsage(runner: runner).buildCacheBytes()
        XCTAssertEqual(size, 9 * 1024)
        try await DiskUsage(runner: runner).deleteBuildCache()
        XCTAssertEqual(runner.calls.last, ["container", "builder", "delete", "--force"])

        let stopped = FakeRunner()
        stopped.on(["container"], status: 1)
        let unknown = await DiskUsage(runner: stopped).buildCacheBytes()
        XCTAssertNil(unknown)
    }

    func testDeletesTheVolumes() async throws {
        let runner = FakeRunner()
        let usage = DiskUsage(runner: runner)

        try await usage.deleteVolumes(named: [])
        try await usage.deleteVolumes(named: ["ww-a-data", "ww-b-data"])

        XCTAssertEqual(runner.calls, [["container", "volume", "delete", "ww-a-data", "ww-b-data"]])
    }

    func testAGroupIsNotAFolderThatIsGone() async {
        let group = FolderGroup(name: "Services", paths: [worktree.path]).target(root: "/groups", projects: [project])
        let volume = ContainerSpec.dataVolumeName(for: group)
        let runner = FakeRunner()
        runner.on(["container", "volume", "list"], output: #"[{"configuration":{"name":"\#(volume)","source":"/v/g.img"}}]"#)
        runner.on(["du"], output: "4\t/v/g.img\n")

        let usage = await DiskUsage(runner: runner).usage(of: [project], groups: [group])

        XCTAssertEqual(usage.groups, [group.path: 4 * 1024])
        XCTAssertEqual(usage.unusedVolumes, [:])
    }

    func testAllVolumesThatCanGoLeaveOutTheRunningContainers() {
        let groups = ["A", "B"].map { FolderGroup(name: $0, paths: []).target(root: "/groups", projects: []) }
        let usage = WorkspaceDiskUsage(
            projects: [project.path: ProjectDiskUsage(folders: 0, volumes: [project.path: 1, worktree.path: 1])],
            groups: [groups[0].path: 1, groups[1].path: 1], unusedVolumes: ["ww-gone-data": 1])

        XCTAssertEqual(usage.deletableVolumes(of: [project], groups: groups, running: [project.path, groups[0].path]),
                       [ContainerSpec.dataVolumeName(for: worktree), ContainerSpec.dataVolumeName(for: groups[1]), "ww-gone-data"])
    }

    func testACleanUpGoesOnAfterAnErrorAndThrowsTheFirst() async {
        let other = Sample.project("project2")
        let runner = FakeRunner()
        runner.on(["container", "volume", "delete"], status: 1, errorOutput: "volume in use")
        runner.on(["git"], status: 1, errorOutput: "gc failed")

        do {
            try await DiskUsage(runner: runner).cleanUp([project, other], volumes: ["ww-a-data"])
            XCTFail("The clean up must throw.")
        } catch {
            XCTAssertTrue(error.localizedDescription.contains("volume in use"), error.localizedDescription)
        }
        XCTAssertEqual(runner.calls.map { $0[0] }, ["container", "git", "git"])
    }
}
