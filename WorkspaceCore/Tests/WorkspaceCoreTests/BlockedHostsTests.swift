import XCTest
@testable import WorkspaceCore

final class BlockedHostsTests: XCTestCase {
    func testOffersOnlyNewHostNamesThatACommandCanNeed() {
        let blocked = ["codeberg.org", "mobile.events.data.microsoft.com", "Img.shields.io", "codeberg.org", "pypi.org",
                       "closed.example", "-f/etc/passwd", "@evil.example", "a.example,b.example", "a b"]
        XCTAssertEqual(BlockedHosts.offered(blocked, allowed: ["PyPI.org"], dismissed: ["closed.example"]),
                       ["codeberg.org", "img.shields.io"])
    }

    func testAllowsAHostInTheRunningContainerAsRoot() async {
        let runner = FakeRunner()
        let containers = ContainerManager(runner: runner)
        let allowed = await containers.allow(host: "codeberg.org", containerName: "ww-a")
        XCTAssertTrue(allowed)
        XCTAssertEqual(runner.calls, [["container", "exec", "--user", "root", "ww-a", "/bin/sh", "-c", BlockedHosts.allowScript, "sh", "codeberg.org"]])

        let option = await containers.allow(host: "-f/etc/passwd", containerName: "ww-a")
        XCTAssertFalse(option)
        XCTAssertEqual(runner.calls.count, 1, "dig must not get an option as the host")
        runner.on(["container", "exec"], status: 1)
        let failed = await containers.allow(host: "codeberg.org", containerName: "ww-a")
        XCTAssertFalse(failed)
    }
}
