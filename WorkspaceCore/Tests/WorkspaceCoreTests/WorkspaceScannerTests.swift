import XCTest
@testable import WorkspaceCore

final class WorkspaceScannerTests: XCTestCase {
    private let root = Sample.root

    private func folders() -> FakeFolders {
        FakeFolders(
            subfolders: [root: ["project2", "project1", "worktrees", "notes"]],
            folders: [root + "/project1/.git", root + "/project2/.git"]
        )
    }

    func testFindsProjectsWithGitFolderInNameOrder() async throws {
        let runner = FakeRunner()
        let scanner = WorkspaceScanner(runner: runner, folders: folders())
        let snapshot = try await scanner.scan(rootPath: root + "/")

        XCTAssertEqual(snapshot.rootPath, root)
        XCTAssertEqual(snapshot.projects.map(\.name), ["project1", "project2"])
        XCTAssertEqual(snapshot.worktreesPath, root + "/worktrees")
    }

    func testProjectFolderAsRootUsesItsParent() async throws {
        let scanner = WorkspaceScanner(runner: FakeRunner(), folders: folders())
        let snapshot = try await scanner.scan(rootPath: root + "/project1/")

        XCTAssertEqual(snapshot.rootPath, root)
        XCTAssertEqual(snapshot.projects.map(\.name), ["project1", "project2"])
    }

    func testAssignsWorktreesToTheirProject() async throws {
        let runner = FakeRunner()
        runner.on(["git", "-C", root + "/project1"] + HostGit.safeOptions, output: """
        worktree \(root)/project1
        HEAD 1
        branch refs/heads/develop

        worktree \(root)/worktrees/project1-main
        HEAD 2
        branch refs/heads/main

        worktree \(root)/worktrees/project1-feature1/
        HEAD 3
        branch refs/heads/feature1
        """)
        let scanner = WorkspaceScanner(runner: runner, folders: folders())
        let project = try await scanner.scan(rootPath: root).projects[0]

        XCTAssertEqual(project.mainCheckout.branch, "develop")
        XCTAssertEqual(project.mainCheckout.kind, .mainCheckout)
        XCTAssertEqual(project.worktrees.map(\.name), ["project1-feature1", "project1-main"])
        XCTAssertEqual(project.worktrees[0].path, root + "/worktrees/project1-feature1")
        XCTAssertEqual(project.worktrees[0].projectPath, root + "/project1")
        XCTAssertEqual(project.worktrees[1].branch, "main")
    }

    func testFindsTargetByPath() async throws {
        let runner = FakeRunner()
        runner.on(["git", "-C", root + "/project1"] + HostGit.safeOptions,
                  output: "worktree \(root)/project1\n\nworktree \(root)/worktrees/project1-main\nbranch refs/heads/main\n")
        let snapshot = try await WorkspaceScanner(runner: runner, folders: folders()).scan(rootPath: root)

        XCTAssertEqual(snapshot.target(withPath: root + "/project2")?.kind, .mainCheckout)
        XCTAssertEqual(snapshot.target(withPath: root + "/worktrees/project1-main")?.kind, .worktree)
        XCTAssertNil(snapshot.target(withPath: "/other"))
    }

    func testGitFailureStopsTheScan() async {
        let runner = FakeRunner()
        runner.on(["git"], status: 128, errorOutput: "fatal: not a git repository")
        let scanner = WorkspaceScanner(runner: runner, folders: folders())
        do {
            _ = try await scanner.scan(rootPath: root)
            XCTFail("Expected an error")
        } catch let error as CommandError {
            XCTAssertEqual(error.result.status, 128)
            XCTAssertTrue(error.localizedDescription.contains("fatal: not a git repository"))
        } catch {
            XCTFail("Unexpected error \(error)")
        }
    }

    func testFileManagerReaderSkipsHiddenFoldersAndFiles() throws {
        let base = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: base.appendingPathComponent("visible"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: base.appendingPathComponent(".hidden"), withIntermediateDirectories: true)
        try "x".write(to: base.appendingPathComponent("file.txt"), atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: base) }

        let reader = FileManagerFolderReader()
        XCTAssertEqual(reader.subfolderNames(of: base.path), ["visible"])
        XCTAssertTrue(reader.isFolder(base.appendingPathComponent("visible").path))
        XCTAssertFalse(reader.isFolder(base.appendingPathComponent("file.txt").path))
    }

    func testProjectSelectionDiffersFromTheMainCheckout() {
        let project = Sample.project("project1")
        let snapshot = WorkspaceSnapshot(rootPath: root, projects: [project])
        let selection = WorkspaceSnapshot.selection(ofProject: project.path)
        XCTAssertNotEqual(selection, project.mainCheckout.path)
        XCTAssertEqual(snapshot.project(forSelection: selection), project)
        XCTAssertNil(snapshot.target(withPath: selection))
        XCTAssertNil(snapshot.project(forSelection: project.path))
    }

    func testAProjectWithOnlyOneFolderSelectsTheFolder() {
        let single = Sample.project("project1")
        XCTAssertEqual(single.onlyFolder, single.mainCheckout)
        XCTAssertEqual(single.selection, single.mainCheckout.path)
        let project = Sample.project("project1", worktrees: [Sample.worktree("project1-a", project: "project1")])
        XCTAssertNil(project.onlyFolder)
        XCTAssertEqual(project.selection, WorkspaceSnapshot.selection(ofProject: project.path))
    }

    func testWindowTitleShowsTheProjectAndTheBranch() {
        let worktree = Sample.worktree("project1-feature1", project: "project1", branch: "feature1")
        let project = Sample.project("project1", worktrees: [worktree])
        let snapshot = WorkspaceSnapshot(rootPath: Sample.root, projects: [project])
        XCTAssertTrue(snapshot.windowTitle(forSelection: worktree.path) == ("project1", "feature1"))
        XCTAssertTrue(snapshot.windowTitle(forSelection: project.path) == ("project1", "main"))
        XCTAssertTrue(snapshot.windowTitle(forSelection: WorkspaceSnapshot.selection(ofProject: project.path)) == ("project1", ""))
        XCTAssertTrue(snapshot.windowTitle(forSelection: nil) == ("Code Grail", ""))
    }
}
