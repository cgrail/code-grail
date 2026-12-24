import XCTest
@testable import WorkspaceCore

/// The commands that wait until the packages are installed or the project is built.
final class ProjectActionsInstallTests: XCTestCase {
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: root) }

    private func write(_ files: [String: String]) throws {
        for (name, text) in files {
            let url = root.appendingPathComponent(name)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try text.write(to: url, atomically: true, encoding: .utf8)
        }
    }

    private var groups: [ProjectActionGroup] { ProjectActions.groups(in: root.path, macOS: false) }
    private var shown: [String] { groups.flatMap { $0.main + $0.others }.map(\.line) }

    func testScriptsWaitForTheInstall() throws {
        try write(["package.json": #"{"scripts":{"dev":"x","lint":"x","install":"x"},"devDependencies":{"vite":"1"}}"#, "pnpm-lock.yaml": ""])
        XCTAssertEqual(shown, ["pnpm install"])
        var commands = FolderCommands()
        for line in ["pnpm run dev", "pnpm run dev", "pnpm dev", "pnpm install", "docker ps"] { commands.record(line, path: "/a") }
        XCTAssertEqual(commands.top(path: "/a", groups: groups), ["docker ps", "pnpm install"], "also the commands that ran before")
        try write(["node_modules/a": ""])
        XCTAssertEqual(shown, ["pnpm run dev", "pnpm run install", "pnpm run lint", "pnpm install"])
        for _ in 1...3 { commands.record("pnpm install", path: "/a") }
        commands.record("pnpm i", path: "/a")
        XCTAssertEqual(commands.top(path: "/a", groups: groups), ["pnpm run dev", "docker ps", "pnpm dev"], "the install is done")
    }

    func testAWorkspaceHasItsPackagesInTheRoot() throws {
        let ui = #"{"scripts":{"test":"x"},"dependencies":{"a":"1"}}"#
        try write(["package.json": #"{"workspaces":["ui"]}"#, "ui/package.json": ui])
        XCTAssertEqual(shown, ["npm install", "cd ui && npm install"])
        XCTAssertEqual(groups.last?.waiting.map(\.line), ["cd ui && npm run test", "cd ui && npm test"])
        try write(["node_modules/a": ""])
        XCTAssertEqual(shown, ["npm install", "cd ui && npm run test", "cd ui && npm install"])
        try write(["package.json": "{}"])
        XCTAssertEqual(shown, ["npm install", "cd ui && npm install"], "without a workspace, ui needs its own packages")
    }

    func testPythonWaitsForItsVenv() throws {
        try write(["requirements.txt": "", "main.py": ""])
        XCTAssertEqual(shown, ["python3 -m venv .venv && .venv/bin/pip install -r requirements.txt"])
        XCTAssertEqual(groups.first?.waiting.map(\.command), [".venv/bin/python main.py"])
    }

    func testMavenRunAndTestWaitForTheBuild() throws {
        try write(["pom.xml": "<artifactId>quarkus-maven-plugin</artifactId>"])
        XCTAssertEqual(groups.first?.main.map(\.command), ["mvn install"])
        XCTAssertEqual(groups.first?.waiting.map(\.command), ["mvn quarkus:dev", "mvn test"])
        XCTAssertTrue(shown.contains("mvn clean install"))
        try write(["pom.xml": "<modules><module>a</module></modules>"])
        XCTAssertEqual(groups.first?.main.map(\.command), ["mvn install", "mvn test"], "the results are in the modules")
    }

    func testGradleRunAndTestWaitForTheBuild() throws {
        try write(["build.gradle": "application"])
        XCTAssertEqual(groups.first?.main.map(\.command), ["gradle build"])
        try write(["settings.gradle": "include 'app'"])
        XCTAssertEqual(groups.first?.main.map(\.command), ["gradle build", "gradle run", "gradle test"])
    }
}
