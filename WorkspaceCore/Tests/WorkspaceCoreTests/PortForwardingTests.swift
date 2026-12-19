import XCTest
@testable import WorkspaceCore

final class PortForwardingTests: XCTestCase {
    func testReadsForwardPortsFromDevContainerWithComments() {
        let file = """
            {
              // The web app
              "name": "app", /* "forwardPorts": [1] */
              "image": "http://example.com/x",
              "forwardPorts": [3000, "5173", "localhost:8080", "db:5432",],
            }
            """
        let ports = PortForwarding.ports(in: "/w", settings: [3000, 9000, 0]) { path in
            path == "/w/.devcontainer/devcontainer.json" ? file : nil
        }
        XCTAssertEqual(ports, [3000, 5173, 8080, 9000])
    }

    func testUsesTheFileInTheProjectFolderAndNoFile() {
        XCTAssertEqual(PortForwarding.ports(in: "/w", settings: []) { $0 == "/w/.devcontainer.json" ? #"{"forwardPorts":[4000]}"# : nil },
                       [4000])
        XCTAssertEqual(PortForwarding.ports(in: "/w", settings: [1]) { _ in "not json" }, [1])
    }

    func testPlanKeepsFreePortsAndMovesUsedOnes() {
        var next = 50000
        let plan = PortForwarding.plan(ports: [3000, 5432], isFree: { $0 == 3000 }, freePort: {
            next += 1
            return next
        })
        XCTAssertEqual(plan, [
            PortForward(containerPort: 3000, hostPort: 3000, relayPort: 40000),
            PortForward(containerPort: 5432, hostPort: 50001, relayPort: 40001),
        ])
        XCTAssertEqual(PortForwarding.plan(ports: [1], isFree: { _ in false }, freePort: { nil }), [])
    }

    func testRunArgumentsPublishTheRelayPorts() {
        let spec = ContainerSpec(target: Sample.worktree("project1-main", project: "project1"), settings: .defaults,
                                 hostPort: 1, token: "t", gitIdentity: nil,
                                 ports: [PortForward(containerPort: 3000, hostPort: 3001, relayPort: 40000)])
        let args = spec.runArguments
        XCTAssertTrue(args.contains("127.0.0.1:3001:40000"))
        XCTAssertTrue(args.contains("WW_PORTS=40000:3000"))
    }
}
