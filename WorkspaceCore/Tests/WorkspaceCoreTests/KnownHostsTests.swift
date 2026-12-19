import XCTest
@testable import WorkspaceCore

final class KnownHostsTests: XCTestCase {
    func testExplainsADomainAndItsSubdomainsWithTheMostSpecificFirst() {
        XCTAssertEqual(KnownHosts.about("mobile.events.data.microsoft.com"), "VS Code usage data (telemetry). Not needed. Blocking it is fine.")
        XCTAssertEqual(KnownHosts.about("statsig.anthropic.com"), "Claude Code: feature flags and usage data. Claude Code works without it.")
        XCTAssertEqual(KnownHosts.about("api.anthropic.com"), "Claude Code: the Claude service. Claude Code needs it.")
        XCTAssertNil(KnownHosts.about("notgithub.com"))
        XCTAssertNil(KnownHosts.about("74.151.238.139"))
    }
}
