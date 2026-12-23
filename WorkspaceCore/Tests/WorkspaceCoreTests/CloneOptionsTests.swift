import XCTest
@testable import WorkspaceCore

final class CloneOptionsTests: XCTestCase {
    func testCloneSetsTheOptionsOfTheNewProject() throws {
        var settings = try JSONDecoder().decode(AppSettings.self, from: Data(#"{"memoryGB": 4}"#.utf8))
        var options = settings.cloneOptions
        XCTAssertTrue(options.startsAutomaticallyShown)
        options.startsAutomatically = false
        options.runtime = .vm
        XCTAssertFalse(options.startsAutomaticallyShown, "a VM gets its own default")
        options.startsAutomatically = true
        options.memoryGB = 8
        XCTAssertTrue(options.updatesAutomatically, "on by default")
        options.updatesAutomatically = false
        let project = Sample.project("app")
        settings.apply(options, projectPath: project.path)
        XCTAssertEqual(settings.runtime(project.mainCheckout), .vm)
        XCTAssertTrue(settings.startsAutomatically(project.mainCheckout))
        XCTAssertEqual(settings.memoryGB(projectPath: project.path), 8)
        XCTAssertFalse(settings.updatesAfterFetch(project.mainCheckout.path, changedFiles: 0))
        settings.apply(settings.cloneOptions, projectPath: "/other")
        XCTAssertEqual(settings.projectMemoryGB.keys.sorted(), [project.path], "the default memory needs no own value")
    }

    func testCloneLimitsTheNetworkOnlyWhenTheUserSelectsIt() {
        var settings = AppSettings.defaults
        var options = settings.cloneOptions
        settings.apply(options, projectPath: "/open")
        XCTAssertEqual(settings.environments, [], "the default needs no own value")

        options.network = .allowedHosts
        options.runtime = .vm
        settings.setVMFirewall(false, projectPath: "/limited")
        settings.apply(options, projectPath: "/limited")
        XCTAssertTrue(settings.containerSettings(projectPath: "/limited").firewallEnabled)
        XCTAssertTrue(settings.vmFirewall(projectPath: "/limited"))

        options.runtime = .mac
        settings.apply(options, projectPath: "/limited")
        XCTAssertFalse(settings.containerSettings(projectPath: "/limited").firewallEnabled, "the form shows no network for the Mac")
    }
}
