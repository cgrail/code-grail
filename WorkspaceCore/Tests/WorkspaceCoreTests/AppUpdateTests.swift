import XCTest
@testable import WorkspaceCore

final class AppUpdateTests: XCTestCase {
    private let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    private var app: URL { root.appendingPathComponent("Applications/CodeGrail.app") }
    private var folder: URL { root.appendingPathComponent("update") }
    private var newApp: URL { folder.appendingPathComponent("CodeGrail.app") }
    private let runner = FakeRunner()

    override func setUpWithError() throws { try Self.writeApp(app, version: "0.9.0") }
    override func tearDown() { try? FileManager.default.removeItem(at: root) }

    private static func writeApp(_ app: URL, version: String) throws {
        let contents = app.appendingPathComponent("Contents")
        try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
        try PropertyListSerialization.data(fromPropertyList: ["CFBundleShortVersionString": version], format: .xml, options: 0)
            .write(to: contents.appendingPathComponent("Info.plist"))
    }

    private func version(of app: URL) -> String? {
        NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist"))?["CFBundleShortVersionString"] as? String
    }

    private func update(dmgVersion: String = "0.10.0") -> AppUpdate {
        AppUpdate(runner: CopyRunner(fake: runner, version: dmgVersion), app: app, currentVersion: "0.9.0", folder: folder)
    }

    private func release(_ tag: String) { runner.on(["curl", "-fsSL", "--max-time", "60"], output: #"{"tag_name": "\#(tag)"}"#) }
    private var downloads: Int { runner.calls.count { $0.contains("-o") } }

    /// Writes the app of the dmg when `ditto` runs.
    private struct CopyRunner: CommandRunner {
        let fake: FakeRunner
        let version: String

        func run(_ tool: String, _ arguments: [String]) async throws -> CommandResult {
            let result = try await fake.run(tool, arguments)
            if tool == "ditto", result.succeeded { try writeApp(URL(fileURLWithPath: arguments[1]), version: version) }
            return result
        }
    }

    func testDownloadsANewerReleaseOnceAndInstallsIt() async throws {
        release("v0.10.0")
        let ready = try await update().prepare()
        XCTAssertEqual(ready, "0.10.0")
        XCTAssertTrue(runner.calls.contains { $0.last == "https://github.com/cgrail/code-grail/releases/download/v0.10.0/CodeGrail.dmg" })
        XCTAssertTrue(runner.calls.contains { $0.starts(with: ["hdiutil", "detach"]) })

        let again = try await update().prepare()
        XCTAssertEqual(again, "0.10.0")
        XCTAssertEqual(downloads, 1)

        try await update().install()
        XCTAssertEqual(version(of: app), "0.10.0")
    }

    func testDeletesTheOldAppWhenThereIsNoNewerRelease() async throws {
        release("v0.9.0")
        try Self.writeApp(folder.appendingPathComponent("Old.app"), version: "0.8.0")
        let ready = try await update().prepare()
        XCTAssertNil(ready)
        XCTAssertEqual(downloads, 0)
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.path))
    }

    func testAnAppThatIsNotAReleaseGetsNoUpdate() async throws {
        release("v0.10.0")
        runner.on(["codesign"], status: 3)
        let ready = try await update().prepare()
        XCTAssertNil(ready)
        XCTAssertFalse(runner.calls.contains { $0[0] == "curl" })
    }

    func testRefusesADownloadWithAnotherSignatureOrVersion() async throws {
        release("v0.10.0")
        let wrongVersion = try await update(dmgVersion: "0.8.0").prepare()
        XCTAssertNil(wrongVersion)

        runner.on(["codesign", "--verify", "--deep", "--strict", "-R=\(AppUpdate.requirement)", newApp.path], status: 3)
        do { _ = try await update().prepare(); XCTFail("The signature is wrong") } catch {}
        do { try await update().install(); XCTFail("The signature is wrong") } catch {}
        XCTAssertEqual(version(of: app), "0.9.0")
    }

    func testAFailedCopyDetachesTheDmg() async throws {
        release("v0.10.0")
        runner.on(["ditto"], status: 1)
        do { _ = try await update().prepare(); XCTFail("The copy failed") } catch {}
        XCTAssertTrue(runner.calls.contains { $0.starts(with: ["hdiutil", "detach"]) })
    }

    func testAFailedInstallKeepsTheApp() async throws {
        try Self.writeApp(folder.appendingPathComponent("Old.app"), version: "0.8.0")
        // The prepared app is gone.
        do { try await update().install(); XCTFail("There is no new app") } catch {}
        XCTAssertEqual(version(of: app), "0.9.0")
    }

    func testReadsOnlyPlainVersions() {
        XCTAssertEqual(AppUpdate.version(inRelease: Data(#"{"tag_name": "v1.2.3"}"#.utf8)), "1.2.3")
        for tag in ["ghosttykit-1", "v1/../../evil", "v", "v1."] {
            XCTAssertNil(AppUpdate.version(inRelease: Data(#"{"tag_name": "\#(tag)"}"#.utf8)))
        }
        XCTAssertNil(AppUpdate.version(inRelease: Data("no json".utf8)))
    }
}
