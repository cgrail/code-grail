import XCTest
@testable import WorkspaceCore

final class NetworkLogTests: XCTestCase {
    func testGroupsConnectionsWithHostNamesMostRecentFirst() {
        let output = """
            ww-net host 160.79.104.10 api.anthropic.com
            Firewall is active.
            ww-net allow IN= OUT=eth0 SRC=192.168.64.5 DST=160.79.104.10 LEN=60 PROTO=TCP SPT=40000 DPT=443 WINDOW=64240
            ww-net block IN= OUT=eth0 SRC=192.168.64.5 DST=93.184.215.14 LEN=60 PROTO=TCP SPT=40002 DPT=443
            Web UI available at http://localhost:8000
            ww-net allow IN= OUT=eth0 SRC=192.168.64.5 DST=160.79.104.10 LEN=60 PROTO=TCP SPT=40004 DPT=443
            ww-net allow broken line
            """
        XCTAssertEqual(NetworkLog.connections(in: output), [
            NetworkConnection(host: "api.anthropic.com", address: "160.79.104.10", port: 443, isAllowed: true, count: 2),
            NetworkConnection(host: nil, address: "93.184.215.14", port: 443, isAllowed: false, count: 1),
        ])
    }

    func testReadsTheTimeOfTheLastConnection() {
        let output = """
            2026-12-19T10:22:33,123456+00:00 ww-net block IN= OUT=eth0 DST=93.184.215.14 DPT=443
            2026-12-19T10:25:00,000001+00:00 ww-net block IN= OUT=eth0 DST=93.184.215.14 DPT=443
            """
        XCTAssertEqual(NetworkLog.connections(in: output).first?.lastSeen, Date(timeIntervalSince1970: 1_797_675_900))
    }

    func testStartLogLeavesOutTheNetworkLog() async {
        let runner = FakeRunner()
        runner.on(["container", "logs"], output: "ww-net host 1.2.3.4 a.example\nFirewall is active.\n")
        let output = await ContainerManager(runner: runner).output(containerName: "ww-x")
        XCTAssertEqual(output, "ww-net host 1.2.3.4 a.example\nFirewall is active.\n")
        let (report, events) = eventRecorder()
        runner.on(["container", "inspect"], output: #"[{"status":{"state":"running"}}]"#)
        _ = await ContainerManager(runner: runner).waitForEditor(Sample.spec, timeout: 0, interval: 0,
                                                                  isReachable: { _ in false }, report: report)
        XCTAssertTrue(events().contains(.containerOutput("Firewall is active.")))
    }

    func testAllowsBlockedAndBlocksOnlyHostsFromTheSettings() {
        func change(_ host: String?, allowed: Bool) -> FirewallChange? {
            FirewallChange.change(for: NetworkConnection(host: host, address: "1.2.3.4", port: 443, isAllowed: allowed, count: 1),
                                  extraAllowedHosts: ["pypi.org"])
        }
        XCTAssertEqual(change("a.example", allowed: false), .allow("a.example"))
        XCTAssertEqual(change(nil, allowed: false), .allow("1.2.3.4"))
        XCTAssertEqual(change("pypi.org", allowed: true), .block("pypi.org"))
        XCTAssertEqual(change("pypi.org", allowed: false), .block("pypi.org"), "allowed after the blocked connection")
        XCTAssertNil(change("api.anthropic.com", allowed: true))
    }

    func testChangeAddsOnceAndRemoves() {
        XCTAssertEqual(FirewallChange.allow("a.example").applied(to: ["a.example"]), ["a.example"])
        XCTAssertEqual(FirewallChange.allow("a.example").applied(to: []), ["a.example"])
        XCTAssertEqual(FirewallChange.block("a.example").applied(to: ["a.example", "b.example"]), ["b.example"])
    }

    func testFirewallAllowsAnAddressWithoutLookup() {
        XCTAssertTrue(ImageFiles.firewall.contains(#"if [[ "$host" =~ ^[0-9]+(\.[0-9]+){3}$ ]]; then"#))
    }
}
